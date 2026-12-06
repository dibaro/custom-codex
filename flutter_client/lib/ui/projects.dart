import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../chat/controller.dart';
import '../chat/models.dart';
import '../transport.dart';
import 'motion.dart';

Future<bool> editProject(
  BuildContext context,
  ChatController session, [
  Json? project,
]) async =>
    await showDialog<bool>(
      context: context,
      animationStyle: fastAnimation(context),
      barrierDismissible: false,
      builder: (_) => _ProjectEditor(session: session, project: project),
    ) ??
    false;

class ProjectDirectory extends StatefulWidget {
  const ProjectDirectory({
    super.key,
    required this.session,
    required this.onOpen,
    required this.onCreated,
  });
  final ChatController session;
  final ValueChanged<String> onOpen;
  final VoidCallback onCreated;

  @override
  State<ProjectDirectory> createState() => _ProjectDirectoryState();
}

class _ProjectDirectoryState extends State<ProjectDirectory> {
  String query = '';

  Future<void> edit([Json? project]) async {
    final saved = await editProject(context, widget.session, project);
    if (mounted && saved == true && project == null) widget.onCreated();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.session;
    final matches = c.projects.where(
      (p) => [
        p['name'],
        ...?p['rootPaths'] as List?,
      ].any((value) => str(value).toLowerCase().contains(query)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Projects',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              Text('${c.projects.length}'),
              IconButton(
                tooltip: 'Refresh projects',
                onPressed: c.loadingProjects ? null : c.loadProjects,
                icon: const Icon(Icons.refresh),
              ),
              IconButton.filledTonal(
                tooltip: 'New project',
                onPressed: c.connected ? () => edit() : null,
                icon: const Icon(Icons.add),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
          child: TextField(
            decoration: const InputDecoration(
              hintText: 'Search projects',
              isDense: true,
              prefixIcon: Icon(Icons.search, size: 18),
            ),
            onChanged: (value) =>
                setState(() => query = value.trim().toLowerCase()),
          ),
        ),
        if (c.loadingProjects) const LinearProgressIndicator(minHeight: 2),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            children: [
              if (c.projectError != null)
                ListTile(title: Text(c.projectError!)),
              if (matches.isEmpty &&
                  !c.loadingProjects &&
                  c.projectError == null)
                ListTile(
                  title: Text(
                    query.isEmpty
                        ? 'No projects yet.'
                        : 'No matching projects.',
                  ),
                ),
              for (final project in matches)
                ListTile(
                  leading: const Icon(Icons.folder_outlined),
                  title: Text(
                    str(project['name']),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    str((project['rootPaths'] as List?)?.firstOrNull).isEmpty
                        ? 'No folder'
                        : str((project['rootPaths'] as List).first),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => widget.onOpen(str(project['id'])),
                  trailing: IconButton(
                    tooltip: 'Rename ${project['name']}',
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    onPressed: c.connected ? () => edit(project) : null,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ProjectEditor extends StatefulWidget {
  const _ProjectEditor({required this.session, this.project});
  final ChatController session;
  final Json? project;

  @override
  State<_ProjectEditor> createState() => _ProjectEditorState();
}

class _ProjectEditorState extends State<_ProjectEditor> {
  final requestKey = const Uuid().v4();
  late String name = str(widget.project?['name']);
  late String folders = str(widget.session.capabilities['workspaceRoot']);
  bool saving = false, retry = false;
  String? error;
  bool get creating => widget.project == null;

  Future<void> save() async {
    if (saving) return;
    final paths = folders
        .split('\n')
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toSet()
        .toList();
    final controls = RegExp(r'[\x00-\x1f\x7f]');
    if (name.trim().isEmpty ||
        name.trim().length > 200 ||
        controls.hasMatch(name)) {
      setState(
        () =>
            error = 'Enter a single-line project name of up to 200 characters.',
      );
      return;
    }
    if (creating &&
        (paths.length > 8 ||
            paths.any(
              (p) =>
                  !p.startsWith('/') || p.length > 4096 || controls.hasMatch(p),
            ))) {
      setState(
        () => error = 'Use up to eight absolute folder paths, one per line.',
      );
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await widget.session.saveProject(
        name.trim(),
        project: widget.project?['id'],
        key: requestKey,
        folders: paths,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted)
        setState(() {
          saving = false;
          retry = creating && e is! BridgeRpcException;
          error = e.toString();
        });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: AlertDialog(
      title: Text(creating ? 'New project' : 'Rename project'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              autofocus: true,
              initialValue: name,
              enabled: !saving && !retry,
              maxLength: 200,
              decoration: const InputDecoration(labelText: 'Project name'),
              onChanged: (value) => name = value,
            ),
            if (creating)
              TextFormField(
                initialValue: folders,
                enabled: !saving && !retry,
                minLines: 2,
                maxLines: 5,
                decoration: const InputDecoration(
                  labelText: 'Folders (optional)',
                  helperText: 'One existing server folder per line.',
                ),
                onChanged: (value) => folders = value,
              ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: saving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: saving ? null : save,
          child: Text(
            saving
                ? 'Saving…'
                : retry
                ? 'Retry'
                : creating
                ? 'Create'
                : 'Save',
          ),
        ),
      ],
    ),
  );
}
