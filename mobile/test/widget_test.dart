import 'package:dh_live/main.dart';
import 'package:dh_live/platform_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('guide explains direct Android Agora integration', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: GuidePage(
        config: const AppConfig(apiBase: defaultApiBase, hostId: '', apiKey: ''),
        canEdit: false,
        onSaved: () async {},
      ),
    ));

    expect(find.text('Android 集成说明'), findsOneWidget);
    expect(find.text('通话中不可修改'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('完整平台 API 文档'), 300);
    expect(find.text('完整平台 API 文档'), findsOneWidget);
  });
}
