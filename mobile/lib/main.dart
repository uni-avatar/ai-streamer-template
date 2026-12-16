import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'platform_session.dart';

const defaultApiBase = 'https://dhlive.0xii.com/platform';
const _secretStore = FlutterSecureStorage();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(const DhLiveApp());
}

class DhLiveApp extends StatelessWidget {
  const DhLiveApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'DH Live',
    debugShowCheckedModeBanner: false,
    theme: ThemeData.dark(useMaterial3: true),
    home: const HostListPage(),
  );
}

class HostListPage extends StatefulWidget {
  const HostListPage({super.key});

  @override
  State<HostListPage> createState() => _HostListPageState();
}

class _HostListPageState extends State<HostListPage> {
  final _token = TextEditingController();
  List<dynamic> _hosts = [];
  bool _loading = false;
  String? _message;
  static const _api = 'https://api.dvideo.store';

  @override
  void dispose() {
    _token.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final token = _token.text.trim();
    if (!token.startsWith('pk_live_')) {
      setState(() => _message = '请粘贴「快速开始 → 代码模板」的 App 访问 Key');
      return;
    }
    setState(() {
      _loading = true;
      _hosts = [];
      _message = null;
    });
    try {
      final uri = Uri.parse('$_api/v1/embed/hosts')
          .replace(queryParameters: {'k': token});
      final response = await http.get(uri).timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        throw const SessionException('无法读取主播，请检查访问 token');
      }
      final hosts = jsonDecode(response.body)['data'] as List<dynamic>;
      if (mounted) {
        setState(() {
          _hosts = hosts;
          _message = hosts.isEmpty ? '暂无已上线主播' : null;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _message = error is SessionException
              ? error.message
              : '读取主播列表失败，请重试',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _call(Map<String, dynamic> host) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CallPage(
          config: AppConfig(
            apiBase: _api,
            hostId: host['id'] as String,
            apiKey: _token.text.trim(),
          ),
        ),
      ),
    );
    if (mounted) await _load();
  }

  Future<void> _openWeb(String hostId) async {
    try {
      await const MethodChannel('com.uniavatar.dhlive/webview')
          .invokeMethod<void>('open', {
            'hostId': hostId,
            'key': _token.text.trim(),
          });
    } on PlatformException {
      if (mounted) setState(() => _message = '无法打开 WebView');
    }
  }

  Future<void> _chooseCall(Map<String, dynamic> host) async {
    final native = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      builder: (sheetContext) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '与 ${host['name']} 通话',
              style: Theme.of(sheetContext).textTheme.titleLarge,
            ),
            const SizedBox(height: 20),
            const Text('原生通话'),
            const Text('由 App 绘制通话界面，直接使用 Agora SDK。'),
            FilledButton(
              onPressed: () => Navigator.pop(sheetContext, true),
              child: const Text('进入原生通话'),
            ),
            const Divider(height: 28),
            const Text('WebView 通话'),
            const Text('在 App 内打开网页通话界面，复用 H5 的界面和控件。'),
            OutlinedButton(
              onPressed: () => Navigator.pop(sheetContext, false),
              child: const Text('进入 WebView 通话'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || native == null) return;
    if (native) {
      await _call(host);
    } else {
      await _openWeb(host['id'] as String);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('AI 主播'),
      actions: [
        IconButton(
          tooltip: '刷新',
          onPressed: _loading ? null : _load,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: _token,
          enabled: !_loading,
          autocorrect: false,
          enableSuggestions: false,
          onChanged: (_) => setState(() {
            _hosts = [];
            _message = null;
          }),
          decoration: const InputDecoration(labelText: 'Key'),
          onSubmitted: (_) => _load(),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: _loading ? null : _load,
          child: Text(_loading ? '加载中…' : '加载主播'),
        ),
        if (_message != null) Text(_message!),
        for (final host in _hosts.cast<Map<String, dynamic>>())
          ListTile(
            leading: const Icon(Icons.person_outline),
            title: Text(host['name'] as String),
            subtitle: Text(host['status'] == 'online' ? 'Online' : 'Busy'),
            trailing: const Icon(Icons.chevron_right),
            enabled: host['status'] == 'online',
            onTap: host['status'] == 'online'
                ? () => unawaited(_chooseCall(host))
                : null,
          ),
      ],
    ),
  );
}

class CallPage extends StatefulWidget {
  const CallPage({super.key, this.config});
  final AppConfig? config;

  @override
  State<CallPage> createState() => _CallPageState();
}

class _CallPageState extends State<CallPage> with WidgetsBindingObserver {
  AppConfig? _config;
  PlatformSession? _session;
  RtcEngine? _engine;
  int? _remoteUid;
  String? _channel;
  bool _videoReady = false;
  String _status = '等待连接';
  bool _busy = false;
  bool _muted = false;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _config = widget.config;
    if (_config == null) unawaited(_loadConfig());
  }

  Future<void> _loadConfig() async {
    final preferences = await SharedPreferences.getInstance();
    final apiKey = await _secretStore.read(key: 'api_key') ?? '';
    if (!mounted) return;
    setState(
      () => _config = AppConfig(
        apiBase: preferences.getString('api_base') ?? defaultApiBase,
        hostId: preferences.getString('host_id') ?? '',
        apiKey: apiKey,
      ),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.detached) unawaited(_hangUp());
  }

  Future<void> _openDocs() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GuidePage(
          config:
              _config ??
              const AppConfig(apiBase: defaultApiBase, hostId: '', apiKey: ''),
          canEdit: _session == null && !_busy,
          onSaved: _loadConfig,
        ),
      ),
    );
  }

  Future<void> _start() async {
    final config = _config;
    if (config == null || config.hostId.isEmpty || config.apiKey.isEmpty) {
      await _openDocs();
      return;
    }
    final permission = await Permission.microphone.request();
    if (!permission.isGranted) {
      setState(() => _status = '需要麦克风权限才能通话');
      return;
    }
    final generation = ++_generation;
    final session = PlatformSession(
      config,
      onStatus: (status) {
        if (mounted && generation == _generation) {
          setState(() => _status = status);
        }
      },
      onRemoteVideo: (engine, uid, channel) {
        if (mounted && generation == _generation) {
          setState(() {
            _engine = engine;
            _remoteUid = uid;
            _channel = channel;
          });
        }
      },
      onFirstVideoFrame: () {
        if (mounted && generation == _generation) {
          setState(() => _videoReady = true);
        }
      },
      onEnded: (reason) {
        if (mounted && generation == _generation) unawaited(_hangUp(reason));
      },
    );
    setState(() {
      _session = session;
      _busy = true;
      _status = '正在连接…';
    });
    try {
      await session.start();
    } catch (error) {
      if (mounted && generation == _generation) {
        setState(() {
          _session = null;
          _status = error.toString();
        });
      }
    } finally {
      if (mounted && generation == _generation) setState(() => _busy = false);
    }
  }

  Future<void> _hangUp([String reason = '会话已结束']) async {
    ++_generation;
    final session = _session;
    if (mounted) {
      setState(() {
        _session = null;
        _engine = null;
        _remoteUid = null;
        _channel = null;
        _videoReady = false;
        _busy = false;
        _muted = false;
        _status = reason;
      });
    }
    await session?.close();
  }

  Future<void> _toggleMute() async {
    final session = _session;
    if (session == null) return;
    try {
      await session.setMuted(!_muted);
      if (mounted) setState(() => _muted = session.muted);
    } catch (_) {
      if (mounted) setState(() => _status = '切换麦克风失败');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_session?.close() ?? Future<void>.value());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final safeTop = MediaQuery.paddingOf(context).top;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      backgroundColor: const Color(0xFF090D16),
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (_engine != null && _remoteUid != null && _channel != null)
            AgoraVideoView(
              controller: VideoViewController.remote(
                rtcEngine: _engine!,
                canvas: VideoCanvas(
                  uid: _remoteUid,
                  renderMode: RenderModeType.renderModeHidden,
                ),
                connection: RtcConnection(channelId: _channel!),
              ),
            ),
          if (!_videoReady)
            const ColoredBox(
              color: Color(0xFF090D16),
              child: Center(
                child: Text(
                  'DH Live',
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w600,
                    color: Colors.white70,
                  ),
                ),
              ),
            ),
          Positioned(
            top: safeTop + 12,
            right: 16,
            child: IconButton.filledTonal(
              tooltip: widget.config == null ? '文档与设置' : '返回主播列表',
              onPressed: widget.config == null
                  ? _openDocs
                  : () => Navigator.maybePop(context),
              icon: Icon(
                widget.config == null
                    ? Icons.menu_book_outlined
                    : Icons.arrow_back,
              ),
            ),
          ),
          Positioned(
            top: safeTop + 20,
            left: 16,
            right: 78,
            child: Align(
              alignment: Alignment.topLeft,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  child: Text(_status, style: const TextStyle(fontSize: 13)),
                ),
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: safeBottom + 24,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_session == null)
                  FilledButton.icon(
                    onPressed: _busy ? null : _start,
                    icon: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.call),
                    label: Text(_busy ? '连接中…' : '开始'),
                  )
                else ...[
                  FilledButton.tonalIcon(
                    onPressed: _busy ? null : _toggleMute,
                    icon: Icon(_muted ? Icons.mic_off : Icons.mic),
                    label: Text(_muted ? '取消静音' : '静音'),
                  ),
                  const SizedBox(width: 12),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.red.shade700,
                    ),
                    onPressed: () => unawaited(_hangUp()),
                    icon: const Icon(Icons.call_end),
                    label: const Text('结束'),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class GuidePage extends StatelessWidget {
  const GuidePage({
    super.key,
    required this.config,
    required this.canEdit,
    required this.onSaved,
  });

  final AppConfig config;
  final bool canEdit;
  final Future<void> Function() onSaved;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('文档与设置')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        ListTile(
          leading: const Icon(Icons.settings_outlined),
          title: const Text('连接设置'),
          subtitle: Text(canEdit ? '平台地址、角色 ID、API Key' : '通话中不可修改'),
          onTap: canEdit
              ? () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          SettingsPage(config: config, onSaved: onSaved),
                    ),
                  );
                }
              : null,
        ),
        const SizedBox(height: 20),
        const Text(
          '使用说明',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        const Text(
          '1. 在连接设置填写平台 API 地址、已上线的角色 ID 和该租户的 API Key。\n'
          '2. 返回主画面，点“开始”并允许麦克风权限。主播首次准备可能需要几分钟。\n'
          '3. 连接后可静音或结束。结束会释放平台会话和引擎槽位。\n'
          '4. 若提示当前主播未使用 Agora，请联系平台管理员调整该主播所用引擎的 RTC 配置。',
        ),
        const SizedBox(height: 24),
        const Text(
          'Android 集成说明',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        const Text(
          '本例由 App 承担集成后端角色，直接连接平台。生产集成通常应把长期 API Key 放在自己的服务端。\n\n'
          '1. 用租户 API Key 调用 POST /v1/hosts/{id}/sessions，设置 control_mode=backend。\n'
          '2. 轮询 GET /v1/realtime/sessions/{id}，直到 status=ready。\n'
          '3. 用返回的 session token 连接 websocket.url，发送 session.initialize；保持连接直到挂断。\n'
          '4. 确认 rtc.provider=agora；用 app_id、channel_id、token、user_id 加入 Agora 频道。发布麦克风，订阅远端音视频；按远端 UID 渲染视频，使用 cover 填满屏幕。\n'
          '5. 本地静音用 muteLocalAudioStream，不停止采集。挂断时离开频道并 DELETE /v1/realtime/sessions/{id}。\n'
          '6. 麦克风需 RECORD_AUDIO 权限。网络或 Agora 断开时结束旧会话，再建立新会话。',
        ),
        const SizedBox(height: 20),
        OutlinedButton.icon(
          onPressed: () => launchUrl(
            Uri.parse('https://dhlive.0xii.com/docs'),
            mode: LaunchMode.externalApplication,
          ),
          icon: const Icon(Icons.open_in_new),
          label: const Text('完整平台 API 文档'),
        ),
      ],
    ),
  );
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.config, required this.onSaved});
  final AppConfig config;
  final Future<void> Function() onSaved;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final TextEditingController _api = TextEditingController(
    text: widget.config.apiBase,
  );
  late final TextEditingController _host = TextEditingController(
    text: widget.config.hostId,
  );
  late final TextEditingController _key = TextEditingController(
    text: widget.config.apiKey,
  );
  final _form = GlobalKey<FormState>();

  @override
  void dispose() {
    _api.dispose();
    _host.dispose();
    _key.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      'api_base',
      _api.text.trim().replaceFirst(RegExp(r'/+$'), ''),
    );
    await preferences.setString('host_id', _host.text.trim());
    await _secretStore.write(key: 'api_key', value: _key.text.trim());
    await widget.onSaved();
    if (mounted) Navigator.pop(context);
  }

  Future<void> _clear() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove('api_base');
    await preferences.remove('host_id');
    await _secretStore.delete(key: 'api_key');
    await widget.onSaved();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('连接设置')),
    body: Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          TextFormField(
            controller: _api,
            decoration: const InputDecoration(labelText: '平台 API 地址'),
            keyboardType: TextInputType.url,
            validator: (value) {
              final uri = Uri.tryParse(value?.trim() ?? '');
              return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty
                  ? null
                  : '请输入 HTTPS 地址';
            },
          ),
          TextFormField(
            controller: _host,
            decoration: const InputDecoration(labelText: '角色 ID'),
            validator: (value) =>
                (value?.trim().isNotEmpty ?? false) ? null : '请输入角色 ID',
          ),
          TextFormField(
            controller: _key,
            decoration: const InputDecoration(labelText: 'API Key'),
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            validator: (value) =>
                (value?.trim().isNotEmpty ?? false) ? null : '请输入 API Key',
          ),
          const SizedBox(height: 24),
          FilledButton(onPressed: _save, child: const Text('保存')),
          TextButton(onPressed: _clear, child: const Text('清除配置')),
        ],
      ),
    ),
  );
}
