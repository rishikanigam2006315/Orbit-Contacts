import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../domain/contact.dart';
import 'book.dart';
import 'preferences.dart';

const ink = Color(0xff162342),
    blue = Color(0xff414bcc),
    green = Color(0xff08745d);

class Orbit extends StatelessWidget {
  final DirectoryRepository repo;
  final ThemeMode initialTheme;
  final Future<void> Function(ThemeMode)? saveTheme;
  Orbit(
    this.repo, {
    super.key,
    this.initialTheme = ThemeMode.system,
    this.saveTheme,
  });
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => const Home()),
      GoRoute(path: '/settings', builder: (_, _) => const SettingsPage()),
      GoRoute(path: '/sync', builder: (_, _) => const SyncPage()),
      GoRoute(path: '/new', builder: (_, _) => const Editor()),
      GoRoute(
        path: '/edit',
        builder: (_, s) => Editor(original: s.extra as Contact),
      ),
      GoRoute(
        path: '/person/:id',
        builder: (_, s) => Details(s.pathParameters['id']!),
      ),
    ],
  );
  @override
  Widget build(BuildContext context) => MultiBlocProvider(
    providers: [
      BlocProvider(create: (_) => Book(repo)),
      BlocProvider(
        create: (_) => Appearance(initialTheme, saveTheme ?? (_) async {}),
      ),
    ],
    child: BlocBuilder<Appearance, ThemeMode>(
      builder:
          (context, mode) => MaterialApp.router(
            debugShowCheckedModeBanner: false,
            routerConfig: router,
            title: 'Orbit',
            theme: orbitTheme(Brightness.light),
            darkTheme: orbitTheme(Brightness.dark),
            themeMode: mode,
          ),
    ),
  );
}

Color syncColor(BuildContext context, Entry e) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return e.attempts > 0
      ? (dark ? const Color(0xffffb4ab) : const Color(0xffb3261e))
      : e.action == null
      ? (dark ? const Color(0xff7de1c4) : green)
      : (dark ? const Color(0xffffcf83) : const Color(0xff83550b));
}

class SyncStatus extends StatelessWidget {
  final Entry entry;
  const SyncStatus(this.entry, {super.key});
  @override
  Widget build(BuildContext context) {
    final color = syncColor(context, entry);
    return Chip(
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      side: BorderSide.none,
      backgroundColor: color.withValues(alpha: .11),
      avatar: Icon(
        entry.attempts > 0
            ? Icons.error_outline
            : entry.action == null
            ? Icons.check_circle_outline
            : Icons.schedule,
        size: 14,
        color: color,
      ),
      label: Text(
        entry.status,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class Portrait extends StatelessWidget {
  final Contact c;
  final double radius;
  const Portrait(this.c, {super.key, this.radius = 24});
  @override
  Widget build(BuildContext context) {
    final initials = Text(
      c.display
          .split(' ')
          .where((v) => v.isNotEmpty)
          .take(2)
          .map((v) => v.characters.first)
          .join()
          .toUpperCase(),
      style: TextStyle(
        fontSize: radius * .65,
        fontWeight: FontWeight.bold,
        color: ink,
      ),
    );
    return CircleAvatar(
      radius: radius,
      backgroundColor:
          const [
            Color(0xffd5e4ff),
            Color(0xffffdfcb),
            Color(0xffc3efdf),
            Color(0xffe7defe),
          ][c.id.codeUnits.last % 4],
      foregroundImage:
          c.image.startsWith('https://') ? NetworkImage(c.image) : null,
      onForegroundImageError: c.image.startsWith('https://') ? (_, _) {} : null,
      child: FittedBox(child: initials),
    );
  }
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  final search = TextEditingController();
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<Book, ViewState>(
    builder: (context, s) {
      final b = context.read<Book>();
      final empty = s.rows.isEmpty;
      final colors = Theme.of(context).colorScheme;
      return Scaffold(
        floatingActionButton: FloatingActionButton(
          backgroundColor: colors.primary,
          foregroundColor: colors.onPrimary,
          tooltip: 'Add contact',
          onPressed: () => context.push('/new'),
          child: const Icon(Icons.add),
        ),
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: b.refresh,
            child: NotificationListener<ScrollUpdateNotification>(
              onNotification: (n) {
                if (n.metrics.axis == Axis.vertical &&
                    n.metrics.extentAfter < 170 &&
                    !s.error &&
                    s.online &&
                    n.scrollDelta != null &&
                    n.scrollDelta! > 0) {
                  b.next();
                }
                return false;
              },
              child: ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(18, 22, 18, 100),
                itemCount: s.rows.length + 2,
                itemBuilder: (context, i) {
                  if (i == 0) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.hub_outlined, color: colors.primary),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'ORBIT',
                                style: TextStyle(
                                  letterSpacing: 3,
                                  color: colors.primary,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            Flexible(
                              child: Text(
                                s.online ? 'Online' : 'Offline',
                                style: TextStyle(
                                  color: syncColor(
                                    context,
                                    Entry(
                                      const Contact('', '', '', ''),
                                      action:
                                          s.online ? null : ActionType.update,
                                    ),
                                  ),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Settings',
                              onPressed: () => context.push('/settings'),
                              icon: const Icon(Icons.settings_outlined),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        const Text(
                          'Contacts',
                          style: TextStyle(
                            fontSize: 34,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1,
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          controller: search,
                          onChanged: (value) {
                            b.search(value);
                            setState(() {});
                          },
                          decoration: InputDecoration(
                            prefixIcon: const Icon(Icons.search),
                            hintText: 'Search name or email',
                            suffixIcon:
                                search.text.isEmpty
                                    ? null
                                    : IconButton(
                                      tooltip: 'Clear search',
                                      onPressed: () {
                                        search.clear();
                                        b.search('');
                                        setState(() {});
                                      },
                                      icon: const Icon(Icons.close),
                                    ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () => context.push('/sync'),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: colors.primaryContainer,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  s.online
                                      ? Icons.cloud_done_outlined
                                      : Icons.cloud_off_outlined,
                                  color: colors.onPrimaryContainer,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        s.online
                                            ? (s.pending == 0
                                                ? 'All changes synced'
                                                : 'Changes queued')
                                            : 'Working offline',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: colors.onPrimaryContainer,
                                        ),
                                      ),
                                      Text(
                                        s.pending == 0
                                            ? 'Contacts saved on this device'
                                            : '${s.pending} awaiting sync · ${s.failed} failed',
                                        style: TextStyle(
                                          color: colors.onPrimaryContainer,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right,
                                  color: colors.onPrimaryContainer,
                                ),
                              ],
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                '${s.rows.length} on device${s.pending > 0 ? "   |   ${s.pending} queued" : ""}',
                                style: TextStyle(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                              PopupMenuButton<ContactSort>(
                                tooltip: 'Sort contacts',
                                icon: const Icon(Icons.sort),
                                initialValue: b.sort,
                                onSelected: b.chooseSort,
                                itemBuilder:
                                    (_) => const [
                                      PopupMenuItem(
                                        value: ContactSort.name,
                                        child: Text('Name A–Z'),
                                      ),
                                      PopupMenuItem(
                                        value: ContactSort.reverseName,
                                        child: Text('Name Z–A'),
                                      ),
                                      PopupMenuItem(
                                        value: ContactSort.city,
                                        child: Text('City'),
                                      ),
                                    ],
                              ),
                              if (s.failed > 0)
                                TextButton(
                                  onPressed: s.online ? b.retry : null,
                                  child: Text(
                                    '${s.failed} failed · Retry sync',
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    );
                  }
                  if (i > s.rows.length) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child:
                            s.busy
                                ? const CircularProgressIndicator()
                                : s.error
                                ? Column(
                                  children: [
                                    const Text('Could not load contacts.'),
                                    TextButton(
                                      onPressed: b.next,
                                      child: const Text('Retry'),
                                    ),
                                  ],
                                )
                                : empty
                                ? Column(
                                  children: [
                                    Icon(
                                      s.online
                                          ? Icons.person_search
                                          : Icons.cloud_off_outlined,
                                      size: 52,
                                      color: colors.primary,
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      b.query.isNotEmpty
                                          ? 'No matching contacts'
                                          : s.online
                                          ? 'Add your first contact'
                                          : 'Offline • Add a contact now or reconnect to load your directory.',
                                      textAlign: TextAlign.center,
                                    ),
                                    if (s.online && s.more)
                                      TextButton(
                                        onPressed: b.next,
                                        child: const Text('Load more'),
                                      ),
                                  ],
                                )
                                : s.more && s.online
                                ? TextButton(
                                  onPressed: b.next,
                                  child: const Text('Load more'),
                                )
                                : const SizedBox.shrink(),
                      ),
                    );
                  }
                  final e = s.rows[i - 1], c = e.person;
                  return Card(
                    elevation: 0,
                    margin: const EdgeInsets.only(bottom: 10),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => context.push('/person/${c.id}'),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Portrait(c),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    c.display,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  for (final value in [c.email, c.phone])
                                    Text(
                                      value.isEmpty ? '—' : value,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: colors.onSurfaceVariant,
                                      ),
                                    ),
                                  SyncStatus(e),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right,
                              color: Colors.blueGrey,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );
    },
  );
}

class Details extends StatelessWidget {
  final String id;
  const Details(this.id, {super.key});
  @override
  Widget build(BuildContext context) => BlocBuilder<Book, ViewState>(
    builder: (context, s) {
      final repo = context.read<Book>().repo;
      final e =
          repo.all.where((v) => v.person.id == id && !v.deleted).firstOrNull;
      if (e == null) {
        return Scaffold(
          appBar: AppBar(),
          body: const Center(child: Text('Contact removed')),
        );
      }
      final c = e.person;
      return Scaffold(
        appBar: AppBar(
          title: const Text('Contact'),
          actions: [
            IconButton(
              tooltip: 'Edit',
              onPressed: () => context.push('/edit', extra: c),
              icon: const Icon(Icons.edit_outlined),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(22),
          children: [
            Center(child: Portrait(c, radius: 48)),
            const SizedBox(height: 16),
            Text(
              c.display,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            Center(child: SyncStatus(e)),
            const SizedBox(height: 24),
            for (final pair
                in {
                  'Email': c.email,
                  'Phone': c.phone,
                  'City': c.city,
                  'Company': c.company,
                  'Role': c.job,
                }.entries)
              ListTile(
                title: Text(pair.key),
                subtitle: SelectableText(pair.value.isEmpty ? '—' : pair.value),
              ),
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
              ),
              icon: const Icon(Icons.delete_outline),
              label: const Text('Delete contact'),
              onPressed: () async {
                final yes = await showDialog<bool>(
                  context: context,
                  builder:
                      (ctx) => AlertDialog(
                        scrollable: true,
                        title: const Text('Delete contact?'),
                        content: Text(c.display),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('Cancel'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('Delete'),
                          ),
                        ],
                      ),
                );
                if (yes == true) {
                  try {
                    await repo.remove(id);
                    if (context.mounted) context.pop();
                  } catch (_) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Could not delete. Try again.'),
                        ),
                      );
                    }
                  }
                }
              },
            ),
          ],
        ),
      );
    },
  );
}

class Editor extends StatefulWidget {
  final Contact? original;
  const Editor({super.key, this.original});
  @override
  State<Editor> createState() => _EditorState();
}

class _EditorState extends State<Editor> {
  final form = GlobalKey<FormState>();
  late final c =
      widget.original ??
      Contact('local-${DateTime.now().microsecondsSinceEpoch}', '', '', '');
  late final values = [c.name, c.email, c.phone];
  bool saving = false;
  Future<void> submit() async {
    if (saving || !form.currentState!.validate()) return;
    form.currentState!.save();
    setState(() => saving = true);
    try {
      await context.read<Book>().repo.save(
        c.edit(values[0], values[1], values[2]),
      );
      if (mounted) context.pop();
    } catch (_) {
      if (mounted) {
        setState(() => saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save. Try again.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.original == null ? 'New contact' : 'Edit contact'),
    ),
    body: Form(
      key: form,
      child: ListView(
        padding: const EdgeInsets.all(22),
        children: [
          const Center(
            child: CircleAvatar(
              radius: 40,
              child: Icon(Icons.person_outline, size: 38),
            ),
          ),
          const SizedBox(height: 28),
          for (int i = 0; i < 3; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: TextFormField(
                initialValue: values[i],
                validator: (v) => validate(i, v ?? ''),
                onSaved: (v) => values[i] = v!.trim(),
                keyboardType:
                    [
                      TextInputType.name,
                      TextInputType.emailAddress,
                      TextInputType.phone,
                    ][i],
                decoration: InputDecoration(
                  labelText: ['Full name', 'Email', 'Phone'][i],
                ),
              ),
            ),
          FilledButton(
            onPressed: saving ? null : submit,
            child: const Text('Save'),
          ),
          const SizedBox(height: 12),
          const Text(
            'Saved on this device. Changes sync automatically when online.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
  );
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Settings')),
    body: BlocBuilder<Appearance, ThemeMode>(
      builder:
          (context, mode) => ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text('Appearance', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    for (final option in ThemeMode.values)
                      RadioListTile<ThemeMode>(
                        value: option,
                        groupValue: mode,
                        onChanged: (value) async {
                          if (value == null) return;
                          try {
                            await context.read<Appearance>().choose(value);
                          } catch (_) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Could not save theme preference.',
                                  ),
                                ),
                              );
                            }
                          }
                        },
                        title: Text(switch (option) {
                          ThemeMode.system => 'System default',
                          ThemeMode.light => 'Light',
                          ThemeMode.dark => 'Dark',
                        }),
                        secondary: Icon(switch (option) {
                          ThemeMode.system => Icons.settings_brightness,
                          ThemeMode.light => Icons.light_mode_outlined,
                          ThemeMode.dark => Icons.dark_mode_outlined,
                        }),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Data & sync',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.sync),
                  title: const Text('Sync center'),
                  subtitle: const Text('Review pending changes'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/sync'),
                ),
              ),
              const SizedBox(height: 24),
              const ListTile(
                leading: Icon(Icons.info_outline),
                title: Text('Orbit Contacts'),
                subtitle: Text('Version 1.1.0 · Offline-first directory'),
              ),
            ],
          ),
    ),
  );
}

class SyncPage extends StatelessWidget {
  const SyncPage({super.key});
  @override
  Widget build(BuildContext context) => BlocBuilder<Book, ViewState>(
    builder: (context, s) {
      final book = context.read<Book>();
      final queue = book.repo.all.where((e) => e.action != null).toList();
      final colors = Theme.of(context).colorScheme;
      return Scaffold(
        appBar: AppBar(title: const Text('Sync center')),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      s.online
                          ? Icons.cloud_done_outlined
                          : Icons.cloud_off_outlined,
                      size: 36,
                      color: colors.primary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      s.online ? 'Connected' : 'Offline',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    Text('${queue.length} queued · ${s.failed} failed'),
                    const SizedBox(height: 8),
                    Text(
                      s.online
                          ? 'Changes sync automatically. Retry failed changes at any time.'
                          : 'Changes are saved safely and will sync when you reconnect.',
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed:
                          s.online && queue.isNotEmpty ? book.retry : null,
                      icon: const Icon(Icons.sync),
                      label: const Text('Sync now'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Pending changes',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (queue.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(
                  child: Text('No pending changes. You’re all caught up.'),
                ),
              ),
            for (final entry in queue)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Icon(
                        entry.deleted
                            ? Icons.delete_outline
                            : Icons.person_outline,
                        color: colors.primary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              entry.person.display,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '${entry.action!.name.toUpperCase()}${entry.attempts > 0 ? " · ${entry.attempts} attempts" : ""}',
                            ),
                            SyncStatus(entry),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}
