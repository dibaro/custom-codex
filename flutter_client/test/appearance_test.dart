import 'package:codexremote_flutter/chat/controller.dart';
import 'package:codexremote_flutter/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _AppearanceSession extends ChatController {
  _AppearanceSession() {
    starting = false;
    connected = true;
    user = {'id': 'theme-test', 'username': 'Theme tester'};
  }

  @override
  Future<void> loadCatalogue({
    bool more = false,
    bool refreshProjects = true,
  }) async {}
}

void main() {
  testWidgets('a theme applies and survives an app restart', (tester) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    const channel = MethodChannel('dev.nulltogeek.codexremote/device');
    String? stored;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.arguments is! Map ||
          call.arguments['scope'] != 'device' ||
          call.arguments['key'] != 'appearance') {
        return null;
      }
      if (call.method == 'put') stored = call.arguments['value'] as String?;
      if (call.method == 'get') return stored;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Future<void> openApp() async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [chatProvider.overrideWith((_) => _AppearanceSession())],
          child: const CustomCodex(),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> openSettings() async {
      await tester.tap(find.byTooltip('Open navigation'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Theme tester'));
      await tester.pumpAndSettle();
    }

    MaterialApp materialApp() => tester.widget(find.byType(MaterialApp));

    await openApp();
    final systemDarkSurface = materialApp().darkTheme!.colorScheme.surface;
    expect(materialApp().themeMode, ThemeMode.system);
    await openSettings();
    await tester.tap(find.text('Theme'));
    await tester.pumpAndSettle();
    expect(find.text('Ocean'), findsOneWidget);
    expect(find.text('Forest'), findsOneWidget);
    await tester.tap(find.text('Midnight'));
    await tester.pumpAndSettle();
    expect(stored, 'midnight');
    expect(materialApp().themeMode, ThemeMode.dark);
    expect(
      materialApp().darkTheme!.colorScheme.surface,
      isNot(systemDarkSurface),
    );

    await tester.pumpWidget(const SizedBox());
    await openApp();
    expect(materialApp().themeMode, ThemeMode.dark);
    await openSettings();
    expect(find.text('Midnight'), findsOneWidget);
  });
}
