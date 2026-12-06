import 'package:flutter/material.dart';

import '../chat/controller.dart';
import '../chat/models.dart';
import '../transport.dart';
import 'motion.dart';
import 'theme.dart';

class ProjectFiles extends StatefulWidget {
  const ProjectFiles({super.key, required this.session, required this.project});
  final ChatController session;
  final Json project;

  @override
  State<ProjectFiles> createState() => _ProjectFilesState();
}

class _ProjectFilesState extends State<ProjectFiles> {
  final _editor = TextEditingController(), _query = TextEditingController();
  List<Json> _rows = [];
  List<String> get _roots =>
      (widget.project['rootPaths'] as List).whereType<String>().toList();
  int _root = 0, _operation = 0;
  int? _next;
  String _folder = '', _original = '', _path = '', _revision = '';
  String? _error, _notice;
  bool _busy = false, _writable = false, _searching = false;
  bool get _dirty => _path.isNotEmpty && _editor.text != _original;

  @override
  void initState() {
    super.initState();
    _list('');
  }

  @override
  void dispose() {
    _editor.dispose();
    _query.dispose();
    super.dispose();
  }

  Future<Json> _file(String action, String path, [Json extras = const {}]) =>
      widget.session.bridge.json(
        'POST',
        '/v1/files',
        body: {
          'action': action,
          'projectId': widget.project['id'],
          'rootIndex': _root,
          'path': path,
          ...extras,
        },
      );

  Future<void> _execute(Future<void> Function(int) operation) async {
    final generation = ++_operation;
    setState(() {
      _busy = true;
      _error = _notice = null;
    });
    try {
      await operation(generation);
    } catch (error) {
      if (mounted && generation == _operation)
        setState(() => _error = error.toString());
    } finally {
      if (mounted && generation == _operation) setState(() => _busy = false);
    }
  }

  Future<void> _list(String folder, {int? offset, String? search}) =>
      _execute((generation) async {
        final result = await _file(search == null ? 'list' : 'search', folder, {
          if (offset != null) 'offset': offset,
          if (search != null) 'query': search,
        });
        if (!mounted || generation != _operation) return;
        setState(() {
          _folder = folder;
          _searching = search != null;
          _rows = [
            ...(offset != null ? _rows : <Json>[]),
            ...rows(result['entries']),
          ];
          _next = result['nextOffset'] as int?;
          if (result['truncated'] == true)
            _notice = 'Search reached its result limit.';
        });
      });

  Future<void> _read(String path) => _execute((generation) async {
    final result = await _file('read', path);
    if (!mounted || generation != _operation) return;
    setState(() {
      _path = path;
      _revision = str(result['revision']);
      _original = str(result['content']);
      _writable = result['writable'] == true;
      _editor.text = _original;
    });
  });

  Future<void> _save() => _execute((generation) async {
    final value = _editor.text;
    final result = await _file('write', _path, {
      'revision': _revision,
      'content': value,
    });
    if (!mounted || generation != _operation) return;
    setState(() {
      _revision = str(result['revision']);
      _original = value;
      _notice = 'Saved.';
    });
  });

  Future<bool> _discard() async {
    if (!_dirty) return true;
    final choice = await showDialog<bool>(
      context: context,
      animationStyle: fastAnimation(context),
      builder: (context) => AlertDialog(
        title: const Text('Discard unsaved edits?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep editing'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    return choice == true;
  }

  Future<void> _close() async {
    if (await _discard() && mounted) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width > 830;
    final height = (MediaQuery.sizeOf(context).height * .73).clamp(
      220.0,
      620.0,
    );
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && !_busy) _close();
      },
      child: Dialog(
        insetPadding: const EdgeInsets.all(14),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 970),
          child: SizedBox(
            width: 940,
            height: height,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(13, 5, 6, 5),
                  child: Row(
                    children: [
                      Icon(
                        Icons.folder_open_outlined,
                        color: context.colors.primary,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          str(widget.project['name']),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close project files',
                        onPressed: _busy ? null : _close,
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ),
                if (_busy)
                  const LinearProgressIndicator(minHeight: 2)
                else
                  const Divider(),
                if (_error != null || _notice != null)
                  Padding(
                    padding: const EdgeInsets.all(7),
                    child: Text(
                      _error ?? _notice!,
                      style: TextStyle(
                        color: _error != null
                            ? Theme.of(context).colorScheme.error
                            : context.colors.primary,
                      ),
                    ),
                  ),
                Expanded(
                  child: wide
                      ? Row(
                          children: [
                            SizedBox(width: 280, child: _browser()),
                            const VerticalDivider(width: 1),
                            Expanded(child: _fileEditor()),
                          ],
                        )
                      : _path.isEmpty
                      ? _browser()
                      : _fileEditor(showBack: true),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _browser() => Column(
    children: [
      if (_roots.length > 1)
        Padding(
          padding: const EdgeInsets.all(8),
          child: DropdownButton<int>(
            value: _root,
            isExpanded: true,
            items: [
              for (var index = 0; index < _roots.length; index++)
                DropdownMenuItem(
                  value: index,
                  child: Text(_roots[index], overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: _busy
                ? null
                : (index) async {
                    if (index == null || !await _discard() || !mounted) return;
                    setState(() {
                      _root = index;
                      _path = '';
                      _rows = [];
                      _query.clear();
                    });
                    await _list('');
                  },
          ),
        ),
      Padding(
        padding: const EdgeInsets.all(8),
        child: TextField(
          controller: _query,
          enabled: !_busy,
          onSubmitted: (query) => _list(
            _folder,
            search: query.trim().isEmpty ? null : query.trim(),
          ),
          decoration: InputDecoration(
            hintText: 'Search filenames',
            isDense: true,
            suffixIcon: IconButton(
              tooltip: _searching ? 'Clear search' : 'Search files',
              onPressed: _busy
                  ? null
                  : () {
                      if (_searching) _query.clear();
                      _list(
                        _folder,
                        search: _query.text.trim().isEmpty
                            ? null
                            : _query.text.trim(),
                      );
                    },
              icon: Icon(_searching ? Icons.clear : Icons.search),
            ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Parent folder',
              onPressed: _folder.isEmpty || _busy
                  ? null
                  : () {
                      _query.clear();
                      _list(
                        _folder
                            .split('/')
                            .take(_folder.split('/').length - 1)
                            .join('/'),
                      );
                    },
              icon: const Icon(Icons.arrow_upward, size: 17),
            ),
            Expanded(
              child: Text(
                _folder.isEmpty ? _roots[_root] : _folder,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.colors.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      ),
      Expanded(
        child: ListView(
          children: [
            for (final entry in _rows)
              ListTile(
                dense: true,
                minTileHeight: 37,
                selected: _path == entry['path'],
                title: Text(
                  str(_searching ? entry['path'] : entry['name']),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                leading: Icon(
                  entry['kind'] == 'directory'
                      ? Icons.folder_outlined
                      : Icons.description_outlined,
                  size: 18,
                ),
                onTap: _busy
                    ? null
                    : () async {
                        final path = str(entry['path']);
                        if (entry['kind'] == 'directory') {
                          _query.clear();
                          await _list(path);
                        } else if (entry['kind'] == 'file' &&
                            (path == _path || await _discard()) &&
                            mounted) {
                          if (path != _path) await _read(path);
                        }
                      },
              ),
            if (_next != null)
              TextButton(
                onPressed: _busy ? null : () => _list(_folder, offset: _next),
                child: const Text('Load more files'),
              ),
          ],
        ),
      ),
    ],
  );

  Widget _fileEditor({bool showBack = false}) {
    if (_path.isEmpty)
      return Center(
        child: Text(
          'Select a text file.',
          style: TextStyle(color: context.colors.onSurfaceVariant),
        ),
      );
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            children: [
              if (showBack)
                IconButton(
                  tooltip: 'Back to files',
                  onPressed: _busy
                      ? null
                      : () async {
                          if (await _discard() && mounted)
                            setState(() => _path = '');
                        },
                  icon: const Icon(Icons.arrow_back, size: 18),
                ),
              Expanded(
                child: Text(
                  _path,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                tooltip: 'Reload file',
                onPressed: _busy
                    ? null
                    : () async {
                        if (await _discard() && mounted) await _read(_path);
                      },
                icon: const Icon(Icons.refresh, size: 18),
              ),
              FilledButton(
                onPressed: _writable && _dirty && !_busy ? _save : null,
                child: const Text('Save'),
              ),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: TextField(
              controller: _editor,
              enabled: !_busy,
              readOnly: !_writable,
              maxLines: null,
              expands: true,
              textAlignVertical: TextAlignVertical.top,
              keyboardType: TextInputType.multiline,
              autocorrect: false,
              enableSuggestions: false,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 13,
                height: 1.4,
              ),
              decoration: InputDecoration(
                hintText: _writable ? null : 'Read-only file',
                alignLabelWithHint: true,
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
        ),
      ],
    );
  }
}
