import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import 'chat/controller.dart';
import 'ui/appearance.dart';
import 'ui/login.dart';
import 'ui/motion.dart';
import 'ui/workspace.dart';

final chatProvider = ChangeNotifierProvider<ChatController>(
  (_) => ChatController()..start(),
);

void main() => runApp(const ProviderScope(child: CustomCodex()));

class CustomCodex extends ConsumerWidget {
  const CustomCodex({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (starting, signedIn) = ref.watch(
      chatProvider.select((session) => (session.starting, session.signedIn)),
    );
    final session = ref.watch(chatProvider.notifier);
    final appearance = ref.watch(appearanceProvider);
    final animation = fastAnimation(context);
    return MaterialApp(
      title: 'Custom Codex',
      debugShowCheckedModeBanner: false,
      theme: appearance.theme(Brightness.light),
      darkTheme: appearance.theme(Brightness.dark),
      themeMode: appearance.mode,
      themeAnimationDuration: animation.duration!,
      themeAnimationCurve: animation.curve ?? Curves.linear,
      home: starting
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : ListenableBuilder(
              listenable: session,
              builder: (context, _) => signedIn
                  ? Workspace(session: session)
                  : LoginScreen(session: session),
            ),
    );
  }
}
