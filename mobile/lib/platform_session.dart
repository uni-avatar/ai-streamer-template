import 'dart:convert';
import 'dart:io';

import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:http/http.dart' as http;

class AppConfig {
  const AppConfig({
    required this.apiBase,
    required this.hostId,
    required this.apiKey,
  });

  final String apiBase;
  final String hostId;
  final String apiKey;
  bool get embedded => apiKey.startsWith("pk_live_");
}

class SessionException implements Exception {
  const SessionException(this.message);
  final String message;

  @override
  String toString() => message;
}

class PlatformSession {
  PlatformSession(
    this.config, {
    required this.onStatus,
    required this.onRemoteVideo,
    required this.onFirstVideoFrame,
    required this.onEnded,
  });

  final AppConfig config;
  final void Function(String) onStatus;
  final void Function(RtcEngine, int, String) onRemoteVideo;
  final void Function() onFirstVideoFrame;
  final void Function(String) onEnded;

  String? _sessionId;
  String? _sessionToken;
  WebSocket? _socket;
  RtcEngine? _engine;
  bool _closing = false;
  bool _muted = false;

  bool get muted => _muted;
  bool get active => _sessionId != null;

  Uri get _base => Uri.parse(config.apiBase.replaceFirst(RegExp(r'/+$'), ''));

  Future<Map<String, dynamic>> _request(
    String method,
    String path, [
    Object? body,
  ]) async {
    final uri = Uri.parse('${_base.toString()}$path');
    final request = http.Request(method, uri)
      ..headers['Origin'] = _base.origin
      ..headers['Authorization'] =
          'Bearer ${config.embedded ? _sessionToken ?? '' : config.apiKey}'
      ..headers['Accept'] = 'application/json';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    final response = await http.Response.fromStream(
      await request.send().timeout(const Duration(seconds: 20)),
    );
    if (response.statusCode >= 400) {
      String detail = 'HTTP ${response.statusCode}';
      try {
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        final error = decoded['error'];
        if (error is Map<String, dynamic>) {
          detail = '${error['message'] ?? error['code'] ?? detail}';
        }
      } catch (_) {}
      throw SessionException(detail);
    }
    if (response.body.isEmpty) return {};
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<void> start() async {
    if (active) return;
    _closing = false;
    onStatus('正在创建会话…');
    try {
      final session = config.embedded
          ? await _request('POST', '/v1/embed/sessions', {
              'key': config.apiKey,
              'host_id': config.hostId,
            })
          : await _request(
              'POST',
              '/v1/hosts/${Uri.encodeComponent(config.hostId)}/sessions',
              {
                'control_mode': 'backend',
                'client_context': {'source': 'dh-live-android'},
              },
            );
      _sessionId = session['id'] as String;
      final websocket = session['websocket'] as Map<String, dynamic>;
      _sessionToken = websocket['session_token'] as String;
      if (_closing) {
        final id = _sessionId;
        _sessionId = null;
        if (id != null) await _end(id);
        return;
      }
      var status = session['status'] as String? ?? 'preparing';
      final deadline = DateTime.now().add(const Duration(minutes: 4));
      while (!config.embedded && status == 'preparing' && !_closing) {
        if (DateTime.now().isAfter(deadline)) {
          throw const SessionException('主播准备超时');
        }
        onStatus('主播正在准备…');
        await Future<void>.delayed(const Duration(seconds: 2));
        if (_closing) return;
        final latest = await _request(
          'GET',
          '/v1/realtime/sessions/$_sessionId',
        );
        status = latest['status'] as String? ?? status;
      }
      if (_closing) return;
      if (!config.embedded && status != 'ready') {
        throw SessionException('会话状态：$status');
      }
      final rtc = session['rtc'] as Map<String, dynamic>;
      if (rtc['provider'] != 'agora') {
        throw const SessionException('当前主播未使用 Agora，请切换平台 RTC 配置');
      }
      onStatus('正在连接控制通道…');
      _socket = await WebSocket.connect(
        websocket['url'] as String,
        headers: {
          'Authorization': 'Bearer $_sessionToken',
          'Origin': _base.origin,
        },
        protocols: ['digital-human-v1'],
      ).timeout(const Duration(seconds: 20));
      _socket!.pingInterval = const Duration(seconds: 15);
      _socket!.listen(
        (raw) {
          if (_closing) return;
          try {
            final event = jsonDecode(raw as String) as Map<String, dynamic>;
            final type = event['type'];
            if (type == 'session.ended' || type == 'session.failed') {
              onEnded('会话已结束');
            }
            if (type == 'command.error') onEnded('会话命令失败');
          } catch (_) {}
        },
        onDone: () {
          if (!_closing) onEnded('控制通道已断开');
        },
        onError: (_) {
          if (!_closing) onEnded('控制通道连接失败');
        },
      );
      _socket!.add(
        jsonEncode({
          'type': 'session.initialize',
          'event_id': _newId(),
          'session_id': _sessionId,
          'data': {'protocol_version': '1.0', 'connection_id': _newId()},
        }),
      );
      if (!_closing) await _joinAgora(rtc);
    } catch (_) {
      await close();
      rethrow;
    }
  }

  Future<void> _joinAgora(Map<String, dynamic> rtc) async {
    onStatus('正在连接 Agora…');
    final appId = rtc['app_id'] as String;
    final channel = rtc['channel_id'] as String;
    final token = rtc['token'] as String;
    final uid = int.parse('${rtc['user_id']}');
    final engine = createAgoraRtcEngine();
    _engine = engine;
    await engine.initialize(RtcEngineContext(appId: appId));
    engine.registerEventHandler(
      RtcEngineEventHandler(
        onUserJoined: (connection, remoteUid, elapsed) {
          if (!_closing) onRemoteVideo(engine, remoteUid, channel);
        },
        onFirstRemoteVideoFrame:
            (connection, remoteUid, width, height, elapsed) {
              if (!_closing) {
                onFirstVideoFrame();
                onStatus('可以说话了');
              }
            },
        onUserOffline: (connection, remoteUid, reason) {
          if (!_closing) onEnded('主播已离开');
        },
        onError: (code, message) {
          if (!_closing) onStatus('Agora 错误：${code.name}');
        },
      ),
    );
    await engine.enableAudio();
    await engine.enableVideo();
    await engine.setClientRole(role: ClientRoleType.clientRoleBroadcaster);
    if (_closing) return;
    await engine.joinChannel(
      token: token,
      channelId: channel,
      uid: uid,
      options: const ChannelMediaOptions(
        publishMicrophoneTrack: true,
        publishCameraTrack: false,
        autoSubscribeAudio: true,
        autoSubscribeVideo: true,
      ),
    );
    onStatus('等待主播画面…');
  }

  Future<void> setMuted(bool value) async {
    await _engine?.muteLocalAudioStream(value);
    _muted = value;
  }

  Future<void> close() async {
    if (_closing) return;
    _closing = true;
    _socket?.close();
    _socket = null;
    final engine = _engine;
    _engine = null;
    if (engine != null) {
      await engine.leaveChannel();
      await engine.release();
    }
    final id = _sessionId;
    _sessionId = null;
    _muted = false;
    if (id != null) {
      try {
        await _end(id);
      } catch (_) {}
    }
  }

  Future<void> _end(String id) async {
    if (config.embedded) {
      await _request('POST', '/v1/embed/session/end', {
        'key': config.apiKey,
        'host_id': config.hostId,
      });
    } else {
      await _request('DELETE', '/v1/realtime/sessions/$id');
    }
  }

  String _newId() =>
      '${DateTime.now().microsecondsSinceEpoch}-${_sessionId ?? 'new'}';
}
