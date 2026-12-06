part of 'workspace.dart';

enum _Page { chats, archived, projects, settings }

class _WorkspaceState extends State<Workspace> {
  final scaffold = GlobalKey<ScaffoldState>();
  ChatController get c => widget.session;
  _Page page = _Page.chats;
  bool composing = false, sidebarVisible = true;
  String query = '';
  Timer? searchTimer;

  @override
  void dispose() {
    searchTimer?.cancel();
    super.dispose();
  }

  Future<void> _legacyUpdate() async {
    try {
      final manifest = await c.bridge.json('GET', '/downloads/web.json');
      final hash = str(manifest['sha256']);
      if (manifest['applicationId'] != 'dev.nulltogeek.codexremote.web' ||
          !RegExp(r'^[a-f0-9]{64}$').hasMatch(hash)) {
        throw const FormatException('Invalid APK information.');
      }
      final url = Uri.base.resolve('/downloads/$hash.apk').toString();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        animationStyle: fastAnimation(context),
        builder: (context) => AlertDialog(
          title: Text('Update to ${manifest['versionName']}'),
          content: const Text(
            'Copy the download link and open it in your phone browser over WireGuard. Install this version once to get future updates inside the app.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
            FilledButton(
              onPressed: () async {
                try {
                  await Clipboard.setData(ClipboardData(text: url));
                  if (context.mounted) Navigator.pop(context);
                } catch (_) {
                  if (context.mounted)
                    await showDialog<void>(
                      context: context,
                      animationStyle: fastAnimation(context),
                      builder: (_) => AlertDialog(content: SelectableText(url)),
                    );
                }
              },
              child: const Text('Copy download link'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (mounted) c.show('Could not check for an app update: $error');
    }
  }

  void closeDrawer() {
    if (scaffold.currentState?.isDrawerOpen == true)
      scaffold.currentState!.closeDrawer();
    FocusManager.instance.primaryFocus?.unfocus();
  }

  void navigate(_Page destination, {String? project}) {
    closeDrawer();
    searchTimer?.cancel();
    setState(() {
      page = destination;
      composing = false;
      query = '';
    });
    c.chooseProject(project, archivedView: destination == _Page.archived);
  }

  void startChat() {
    closeDrawer();
    searchTimer?.cancel();
    setState(() {
      composing = true;
      page = _Page.chats;
      query = '';
    });
    c.chooseProject(c.projectId);
  }

  void openChat(Json chat) {
    closeDrawer();
    if (!c.connected) {
      c.show('Reconnect before opening a chat.');
      return;
    }
    setState(() => composing = false);
    c.openChat(chat);
  }

  void search(String value) {
    setState(() => query = value);
    searchTimer?.cancel();
    searchTimer = Timer(
      const Duration(milliseconds: 220),
      () => c.filter(value, c.archived),
    );
  }

  Future<void> createProject() async {
    closeDrawer();
    final saved = await editProject(context, c);
    if (saved && mounted) {
      searchTimer?.cancel();
      setState(() {
        page = _Page.chats;
        composing = false;
        query = '';
      });
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final wide = bounds.maxWidth >= 840;
      final conversation = composing || c.selected != null;
      final scope = c.selected == null
          ? c.projectId
          : projectFor(c.selected!, c.projects, c.assignments);
      final project = c.projects.where((p) => p['id'] == scope).firstOrNull;
      final drawer = Material(
        color: context.colors.surfaceContainerLowest,
        child: SafeArea(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.code),
                title: const Text(
                  'Codex',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 19),
                ),
                trailing: IconButton(
                  tooltip: wide ? 'Hide sidebar' : 'Close navigation',
                  icon: const Icon(Icons.view_sidebar_outlined),
                  onPressed: () {
                    if (wide) {
                      setState(() => sidebarVisible = false);
                    } else {
                      closeDrawer();
                    }
                  },
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  semanticsLabel: 'Refresh chats and projects',
                  onRefresh: c.refreshSidebar,
                  child: CustomScrollView(
                    primary: false,
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                        sliver: SliverList.list(
                          children: [
                            _destination(
                              'New chat',
                              Icons.edit_outlined,
                              c.connected ? startChat : null,
                            ),
                            _SearchBox(
                              value: query,
                              hint: 'Search projects and chats',
                              changed: search,
                            ),
                            _destination(
                              'Chats',
                              Icons.chat_bubble_outline,
                              () => navigate(_Page.chats),
                              selected: !conversation && page == _Page.chats,
                            ),
                            _destination(
                              'Archived',
                              Icons.archive_outlined,
                              () => navigate(_Page.archived),
                              selected: !conversation && page == _Page.archived,
                            ),
                            Row(
                              children: [
                                const Expanded(
                                  child: Padding(
                                    padding: EdgeInsets.only(left: 12),
                                    child: Text('Projects'),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Create project',
                                  icon: const Icon(Icons.add, size: 20),
                                  onPressed: c.connected ? createProject : null,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if ((c.projectError ??
                              (c.archived
                                  ? c.recentChatsError
                                  : c.catalogueError))
                          case final error?)
                        SliverToBoxAdapter(
                          child: ListTile(
                            dense: true,
                            leading: const Icon(Icons.error_outline),
                            title: Text(error),
                            trailing: IconButton(
                              tooltip: 'Retry refresh',
                              onPressed: c.refreshSidebar,
                              icon: const Icon(Icons.refresh),
                            ),
                          ),
                        ),
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        sliver: _Groups(
                          session: c,
                          drawer: true,
                          query: query,
                          openChat: openChat,
                          openProject: (id) =>
                              navigate(_Page.chats, project: id),
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                        sliver: SliverToBoxAdapter(
                          child: _destination(
                            'All projects',
                            Icons.folder_outlined,
                            () => navigate(_Page.projects),
                            selected: !conversation && page == _Page.projects,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: CircleAvatar(
                  radius: 16,
                  backgroundColor: context.colors.surfaceContainer,
                  child: Text(
                    c.username.characters.take(2).toString().toUpperCase(),
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                title: Text(c.username),
                subtitle: Text(
                  c.user?['role'] == 'admin' ? 'Administrator' : 'Settings',
                ),
                trailing: const Icon(Icons.settings_outlined),
                onTap: () => navigate(_Page.settings),
              ),
            ],
          ),
        ),
      );
      final title = conversation
          ? c.title
          : switch (page) {
              _Page.chats => 'Codex',
              _Page.archived => 'Archived chats',
              _Page.projects => 'Projects',
              _Page.settings => 'Settings',
            };
      final displaySidebar = wide && sidebarVisible;
      final content = Column(
        children: [
          SizedBox(
            height: 56,
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Open navigation',
                  icon: const Icon(Icons.view_sidebar_outlined),
                  onPressed: () {
                    if (wide) {
                      setState(() => sidebarVisible = !sidebarVisible);
                    } else {
                      scaffold.currentState?.openDrawer();
                    }
                  },
                ),
                if (conversation)
                  IconButton(
                    tooltip: 'Back to chats',
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () => navigate(page, project: c.projectId),
                  ),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: conversation ? 17 : 20,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (conversation)
                        Text(
                          project == null
                              ? (c.mode == 'chat' ? 'Conversation' : 'Codex')
                              : str(project['name']),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: context.colors.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Start new chat',
                  onPressed: c.connected ? startChat : null,
                  icon: const Icon(Icons.edit_outlined),
                ),
                if (project != null &&
                    c.capabilities['projectFiles'] == true &&
                    (project['rootPaths'] as List?)?.isNotEmpty == true)
                  IconButton(
                    tooltip: 'Project files',
                    icon: const Icon(Icons.folder_open_outlined),
                    onPressed: () => showDialog<void>(
                      context: context,
                      animationStyle: fastAnimation(context),
                      builder: (_) =>
                          ProjectFiles(session: c, project: project),
                    ),
                  ),
                if (c.selected != null)
                  _ChatActions(session: c, chat: c.selected!),
              ],
            ),
          ),
          if (!conversation && (c.notice != null || !c.connected))
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: Text(c.notice ?? 'Reconnecting to Codex…'),
              trailing: IconButton(
                tooltip: c.connected ? 'Dismiss message' : 'Reconnect',
                onPressed: c.connected ? () => c.show(null) : c.reconnect,
                icon: Icon(c.connected ? Icons.close : Icons.refresh),
              ),
            ),
          Expanded(
            child: conversation
                ? Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 860),
                      child: Column(
                        children: [
                          Expanded(
                            child: _Conversation(
                              key: ValueKey((c.threadId, 'conversation')),
                              session: c,
                            ),
                          ),
                          _Composer(
                            key: ValueKey((c.threadId, c.projectId)),
                            session: c,
                          ),
                        ],
                      ),
                    ),
                  )
                : switch (page) {
                    _Page.projects => ProjectDirectory(
                      session: c,
                      onOpen: (id) => navigate(_Page.chats, project: id),
                      onCreated: () {
                        setState(() {
                          page = _Page.chats;
                          composing = false;
                          query = '';
                        });
                      },
                    ),
                    _Page.settings => ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        ListTile(
                          leading: const Icon(Icons.person_outline),
                          title: Text(c.username),
                          subtitle: Text(
                            c.connected ? 'Connected' : 'Reconnecting…',
                          ),
                        ),
                        const AppearanceSettings(),
                        if (Bridge.webApkVersion != null ||
                            Bridge.androidWebView)
                          ListTile(
                            leading: const Icon(Icons.system_update_alt),
                            title: const Text('App updates'),
                            subtitle: Text(
                              Bridge.webApkVersion == null
                                  ? 'Get the latest Android APK'
                                  : 'Installed ${Bridge.webApkVersion} · Check for updates',
                            ),
                            onTap: Bridge.webApkVersion != null
                                ? Bridge.checkApkUpdate
                                : _legacyUpdate,
                          ),
                        if (c.capabilities['passwordChange'] == true)
                          ListTile(
                            leading: const Icon(Icons.lock_outline),
                            title: const Text('Change password'),
                            onTap: () => showDialog<void>(
                              context: context,
                              animationStyle: fastAnimation(context),
                              builder: (_) => _PasswordDialog(session: c),
                            ),
                          ),
                        ListTile(
                          leading: const Icon(Icons.logout),
                          title: const Text('Sign out'),
                          onTap: c.signOut,
                        ),
                      ],
                    ),
                    _ => RefreshIndicator(
                      onRefresh: () => c.loadCatalogue(),
                      child: CustomScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: [
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                            sliver: SliverMainAxisGroup(
                              slivers: [
                                SliverList.list(
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            c.archived
                                                ? 'Archived chats'
                                                : (project?['name'] ??
                                                      (c.projectId == ''
                                                          ? 'No project'
                                                          : 'Your workspace')),
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleLarge
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w600,
                                                ),
                                          ),
                                        ),
                                        if (c.projectId != null)
                                          IconButton(
                                            onPressed: () =>
                                                navigate(_Page.chats),
                                            tooltip: 'All projects',
                                            icon: const Icon(Icons.close),
                                          ),
                                        if (!c.archived)
                                          IconButton.filledTonal(
                                            tooltip: 'New chat',
                                            onPressed: c.connected
                                                ? startChat
                                                : null,
                                            icon: const Icon(Icons.add),
                                          ),
                                      ],
                                    ),
                                    _SearchBox(
                                      value: query,
                                      changed: search,
                                      hint: c.archived
                                          ? 'Search archived chats'
                                          : c.projectId == null
                                          ? 'Search projects and chats'
                                          : 'Search project chats',
                                      filled: true,
                                    ),
                                    if (!c.archived)
                                      Wrap(
                                        spacing: 6,
                                        children: [
                                          for (final tab in [
                                            'Recent',
                                            'Pinned',
                                            'Agent chats',
                                          ])
                                            FilterChip(
                                              label: Text(tab),
                                              showCheckmark: false,
                                              selected:
                                                  tab ==
                                                  (c.pinnedOnly
                                                      ? 'Pinned'
                                                      : c.agentOnly
                                                      ? 'Agent chats'
                                                      : 'Recent'),
                                              onSelected: (_) {
                                                searchTimer?.cancel();
                                                c.filter(
                                                  query,
                                                  false,
                                                  pinned: tab == 'Pinned',
                                                  agents: tab == 'Agent chats',
                                                );
                                              },
                                            ),
                                        ],
                                      ),
                                    if (c.listing)
                                      const LinearProgressIndicator(
                                        minHeight: 2,
                                      ),
                                    if (c.catalogueError != null)
                                      ListTile(
                                        title: Text(c.catalogueError!),
                                        trailing: IconButton(
                                          icon: const Icon(Icons.refresh),
                                          tooltip: 'Retry',
                                          onPressed: () => c.loadCatalogue(),
                                        ),
                                      ),
                                  ],
                                ),
                                _Groups(
                                  session: c,
                                  drawer: false,
                                  query: query,
                                  openChat: openChat,
                                  openProject: (id) =>
                                      navigate(_Page.chats, project: id),
                                ),
                                if (c.nextPage != null)
                                  SliverToBoxAdapter(
                                    child: TextButton(
                                      onPressed: c.listing
                                          ? null
                                          : () => c.loadCatalogue(more: true),
                                      child: const Text('Load more chats'),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  },
          ),
        ],
      );
      return PopScope(
        canPop: !conversation && page == _Page.chats && c.projectId == null,
        onPopInvokedWithResult: (popped, _) {
          if (!popped) {
            if (scaffold.currentState?.isDrawerOpen == true) {
              closeDrawer();
            } else {
              navigate(_Page.chats, project: conversation ? c.projectId : null);
            }
          }
        },
        child: Scaffold(
          key: scaffold,
          drawer: wide
              ? null
              : Drawer(
                  width: (bounds.maxWidth * .88).clamp(0, 330),
                  child: drawer,
                ),
          body: SafeArea(
            child: Row(
              children: [
                if (displaySidebar) ...[
                  SizedBox(width: 272, child: drawer),
                  const VerticalDivider(width: 1),
                ],
                Expanded(child: content),
              ],
            ),
          ),
        ),
      );
    },
  );

  Widget _destination(
    String title,
    IconData icon,
    VoidCallback? tap, {
    bool selected = false,
  }) => ListTile(
    dense: true,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    selected: selected,
    selectedTileColor: context.colors.surfaceContainer,
    leading: Icon(icon, size: 21),
    title: Text(title),
    enabled: tap != null,
    onTap: tap,
  );
}

class _SearchBox extends StatefulWidget {
  const _SearchBox({
    required this.value,
    required this.hint,
    required this.changed,
    this.filled = false,
  });
  final String value, hint;
  final ValueChanged<String> changed;
  final bool filled;
  @override
  State<_SearchBox> createState() => _SearchBoxState();
}

class _SearchBoxState extends State<_SearchBox> {
  late final input = TextEditingController(text: widget.value);
  @override
  void didUpdateWidget(_SearchBox old) {
    super.didUpdateWidget(old);
    if (input.text != widget.value) {
      input.value = TextEditingValue(
        text: widget.value,
        selection: TextSelection.collapsed(offset: widget.value.length),
      );
    }
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: TextField(
      controller: input,
      onChanged: widget.changed,
      decoration: InputDecoration(
        isDense: true,
        hintText: widget.hint,
        prefixIcon: const Icon(Icons.search, size: 19),
        filled: widget.filled,
        fillColor: context.colors.surfaceContainer,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(widget.filled ? 32 : 12),
          borderSide: widget.filled
              ? BorderSide.none
              : BorderSide(color: context.colors.outlineVariant),
        ),
        suffixIcon: widget.value.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                icon: const Icon(Icons.close, size: 18),
                onPressed: () => widget.changed(''),
              ),
      ),
    ),
  );
}

class _Groups extends StatefulWidget {
  const _Groups({
    required this.session,
    required this.drawer,
    required this.query,
    required this.openChat,
    required this.openProject,
  });
  final ChatController session;
  final bool drawer;
  final String query;
  final ValueChanged<Json> openChat;
  final ValueChanged<String> openProject;
  @override
  State<_Groups> createState() => _GroupsState();
}

class _GroupsState extends State<_Groups> {
  final expanded = <String>{''};
  @override
  Widget build(BuildContext context) {
    final c = widget.session;
    final drawer = widget.drawer;
    final grouped = drawer || c.projectId == null && !c.archived;
    final chats = drawer
        ? (c.archived ? c.recentChats : c.chats)
              .where((chat) => chat['archived'] != true && !isAgentChat(chat))
              .toList()
        : c.visibleChats;
    final projects = {for (final p in c.projects) str(p['id']): str(p['name'])};
    final groups = <String, List<Json>>{};
    final q = widget.query.trim().toLowerCase();
    for (final chat in chats) {
      if (drawer &&
          c.archived &&
          q.isNotEmpty &&
          !threadTitle(chat).toLowerCase().contains(q) &&
          !(projects[projectFor(chat, c.projects, c.assignments)] ?? '')
              .toLowerCase()
              .contains(q))
        continue;
      (groups[projectFor(chat, c.projects, c.assignments) ?? ''] ??= []).add(
        chat,
      );
    }
    final ids = <String>{
      ...projects.keys.where(
        (id) =>
            groups.containsKey(id) ||
            (drawer && q.isEmpty) ||
            q.isNotEmpty && projects[id]!.toLowerCase().contains(q),
      ),
      ...groups.keys,
    };
    Widget row(Json chat, String? project) {
      final name = projects[project];
      return ListTile(
        dense: drawer,
        selected: drawer && c.threadId == chat['id'],
        title: Text(
          threadTitle(chat),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: drawer || name == null
            ? null
            : Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
        onTap: () => widget.openChat(chat),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (c.isChatRunning(chat)) const _RunningChatRing(),
            if (!drawer)
              IconButton(
                tooltip: c.isPinned(chat) ? 'Unpin chat' : 'Pin chat',
                icon: Icon(
                  c.isPinned(chat) ? Icons.star : Icons.star_border,
                  size: 19,
                ),
                onPressed: () => c.setPinned(chat, !c.isPinned(chat)),
              ),
            _ChatActions(session: c, chat: chat, compact: true),
          ],
        ),
      );
    }

    if (!drawer &&
        chats.isEmpty &&
        (!grouped || ids.isEmpty) &&
        !c.listing &&
        c.catalogueError == null) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: Text(
              q.isNotEmpty
                  ? 'No matching chats'
                  : c.archived
                  ? 'No archived chats'
                  : c.pinnedOnly
                  ? 'No pinned chats yet'
                  : 'No chats here yet',
            ),
          ),
        ),
      );
    }
    if (!grouped) {
      return SliverList.builder(
        itemCount: chats.length,
        itemBuilder: (context, index) {
          final chat = chats[index];
          return row(chat, projectFor(chat, c.projects, c.assignments));
        },
      );
    }
    final items = [
      for (final id in ids) ...[
        (id, null),
        if (expanded.contains(id) || q.isNotEmpty)
          for (final chat in groups[id] ?? const <Json>[]) (id, chat),
      ],
    ];
    return SliverList.builder(
      itemCount: items.length,
      itemBuilder: (context, index) {
        final (id, chat) = items[index];
        if (chat != null) return row(chat, id);
        return Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Material(
            color: context.colors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(12),
            child: ListTile(
              dense: true,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              leading: Icon(
                id.isEmpty ? Icons.chat_bubble_outline : Icons.folder_outlined,
                size: 20,
              ),
              title: Text(
                projects[id] ??
                    (id.isEmpty ? 'No project' : 'Unavailable project'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: () => setState(() {
                if (!expanded.remove(id)) expanded.add(id);
              }),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${groups[id]?.length ?? 0}',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                  if (projects.containsKey(id))
                    IconButton(
                      tooltip: 'Open project ${projects[id]}',
                      icon: const Icon(Icons.open_in_new, size: 16),
                      onPressed: () => widget.openProject(id),
                    ),
                  Icon(
                    expanded.contains(id) || q.isNotEmpty
                        ? Icons.expand_less
                        : Icons.expand_more,
                    size: 19,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _StarterPrompts extends StatelessWidget {
  const _StarterPrompts({required this.session});
  final ChatController session;
  @override
  Widget build(BuildContext context) {
    final chat = session.mode == 'chat';
    final prompts = chat
        ? [
            (
              'Explore an idea',
              'Think it through together',
              'Help me think through an idea: ',
            ),
            (
              'Explain something',
              'Make a complex topic clear',
              'Explain this step by step: ',
            ),
            (
              'Make a plan',
              'Turn a goal into next steps',
              'Help me make a plan for ',
            ),
            ('Write something', 'Find the right words', 'Help me write '),
          ]
        : [
            (
              'Build something',
              'Turn an idea into working code',
              'Help me build ',
            ),
            (
              'Fix a problem',
              'Investigate and resolve a bug',
              'Help me investigate and fix ',
            ),
            (
              'Review code',
              'Find issues and improvements',
              'Review this project for bugs and explain the most important findings.',
            ),
            (
              'Explore a project',
              'Understand how the pieces fit',
              'Explore this project and explain its structure and how to run it.',
            ),
          ];
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580),
          child: Column(
            children: [
              Icon(chat ? Icons.chat_bubble_outline : Icons.code, size: 32),
              const SizedBox(height: 12),
              Text(
                chat ? 'What can I help with?' : 'What should we build?',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                chat
                    ? 'Ask a question or explore an idea.'
                    : 'Build, explore, and solve problems with Codex.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 20),
              for (final start in [0, 2])
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (index, prompt)
                          in prompts.skip(start).take(2).indexed) ...[
                        if (index == 1) const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => session.useStarter(prompt.$3),
                            style: OutlinedButton.styleFrom(
                              alignment: Alignment.centerLeft,
                              padding: const EdgeInsets.all(12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              side: BorderSide(
                                color: context.colors.outlineVariant,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  prompt.$1,
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  prompt.$2,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
