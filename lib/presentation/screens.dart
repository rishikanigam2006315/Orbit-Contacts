import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../domain/contact.dart';
import 'book.dart';

const ink = Color(0xff162342),
    blue = Color(0xff414bcc),
    green = Color(0xff08745d);

class Orbit extends StatelessWidget {
  final DirectoryRepository repo;
  Orbit(this.repo, {super.key});
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => const Home()),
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
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => Book(repo),
    child: MaterialApp.router(
      debugShowCheckedModeBanner: false,
      routerConfig: router,
      title: 'Orbit',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: blue,
          primary: blue,
          onSurface: ink,
        ),
        scaffoldBackgroundColor: const Color(0xfff5f6fc),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xfff5f6fc),
          foregroundColor: ink,
          centerTitle: false,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderSide: BorderSide.none,
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    ),
  );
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

class Home extends StatelessWidget {
  const Home({super.key});
  @override
  Widget build(BuildContext context) => BlocBuilder<Book, ViewState>(
    builder: (context, s) {
      final b = context.read<Book>();
      final empty = s.rows.isEmpty;
      return Scaffold(
        floatingActionButton: FloatingActionButton(
          backgroundColor: blue,
          foregroundColor: Colors.white,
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
                            const Icon(Icons.hub_outlined, color: blue),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'ORBIT',
                                style: TextStyle(
                                  letterSpacing: 3,
                                  color: blue,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            Flexible(
                              child: Text(
                                s.online ? 'Online' : 'Offline',
                                style: TextStyle(
                                  color: s.online ? green : Colors.brown,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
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
                          onChanged: b.search,
                          decoration: const InputDecoration(
                            prefixIcon: Icon(Icons.search),
                            hintText: 'Search name or email',
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                '${s.rows.length} on device${s.pending > 0 ? "   |   ${s.pending} queued" : ""}',
                                style: const TextStyle(
                                  color: Color(0xff525d79),
                                ),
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
                                      color: blue,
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
                    color: Colors.white,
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
                                      style: const TextStyle(
                                        color: Color(0xff56617b),
                                      ),
                                    ),
                                  Text(
                                    e.status,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color:
                                          e.attempts > 0
                                              ? Colors.red.shade800
                                              : e.action == null
                                              ? green
                                              : Colors.brown,
                                    ),
                                  ),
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
            Text(e.status, textAlign: TextAlign.center),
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
              style: TextButton.styleFrom(foregroundColor: Colors.red.shade800),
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
                  await repo.remove(id);
                  if (context.mounted) context.pop();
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
