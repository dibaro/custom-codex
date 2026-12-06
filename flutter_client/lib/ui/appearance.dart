import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../device_store.dart';
import 'motion.dart';
import 'theme.dart';

final appearanceProvider =
    NotifierProvider<AppearancePreference, WorkspaceAppearance>(
      AppearancePreference.new,
    );

class AppearancePreference extends Notifier<WorkspaceAppearance> {
  bool _changed = false;

  @override
  WorkspaceAppearance build() {
    unawaited(_restore());
    return WorkspaceAppearance.system;
  }

  Future<void> _restore() async {
    final stored = await DeviceStore.value(
      'device',
      'appearance',
    ).catchError((Object _) => null);
    if (!ref.mounted || _changed) return;
    state =
        WorkspaceAppearance.values
            .where((appearance) => appearance.name == stored)
            .firstOrNull ??
        WorkspaceAppearance.system;
  }

  void choose(WorkspaceAppearance appearance) {
    _changed = true;
    state = appearance;
    unawaited(
      DeviceStore.put(
        'device',
        'appearance',
        appearance.name,
      ).catchError((Object _) {}),
    );
  }
}

class AppearanceSettings extends ConsumerWidget {
  const AppearanceSettings({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(appearanceProvider);
    return ListTile(
      leading: const Icon(Icons.palette_outlined),
      title: const Text('Theme'),
      subtitle: Text(current.label),
      onTap: () async {
        final chosen = await showDialog<WorkspaceAppearance>(
          context: context,
          animationStyle: fastAnimation(context),
          builder: (context) => SimpleDialog(
            title: const Text('Choose theme'),
            children: [
              for (final option in WorkspaceAppearance.values)
                ListTile(
                  leading: CircleAvatar(
                    radius: 11,
                    backgroundColor:
                        option.accent ?? context.colors.surfaceContainerHighest,
                  ),
                  title: Text(option.label),
                  selected: current == option,
                  trailing: current == option ? const Icon(Icons.check) : null,
                  onTap: () => Navigator.pop(context, option),
                ),
            ],
          ),
        );
        if (context.mounted && chosen != null) {
          ref.read(appearanceProvider.notifier).choose(chosen);
        }
      },
    );
  }
}
