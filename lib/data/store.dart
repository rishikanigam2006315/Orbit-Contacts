import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:hive/hive.dart';
import '../domain/contact.dart';
import 'api.dart';

class Store implements DirectoryRepository {
  final Box<String> box;
  final Remote remote;
  final _events = StreamController<void>.broadcast();
  late final StreamSubscription<BoxEvent> _watch;
  late final StreamSubscription<bool> _links;
  Timer? _retry;
  bool _busy = false, _again = false, _closed = false;
  @override
  bool online;
  Store(this.box, this.remote, Stream<bool> links, {this.online = false}) {
    _watch = box.watch().listen((_) => _events.add(null));
    _links = links.listen((up) {
      online = up;
      _events.add(null);
      if (up) unawaited(flush());
    });
    if (online) unawaited(flush());
  }
  @override
  Stream<void> get changes => _events.stream;
  Entry _decode(String s) => Entry.fromJson(jsonDecode(s));
  @override
  List<Entry> get all => box.values.map(_decode).toList();
  Entry? _get(String id) => box.containsKey(id) ? _decode(box.get(id)!) : null;
  Future<void> _put(Entry e) => box.put(e.person.id, jsonEncode(e.toJson()));

  @override
  Future<bool> fetch(String query, int skip) async {
    if (!online) throw Problem.offline;
    final (contacts, more) = await remote.page(query, skip);
    if (_closed) return false;
    // Keep acknowledged local overrides and tombstones across simulated refreshes.
    await box.putAll({
      for (final c in contacts)
        if (_get(c.id)?.local != true) c.id: jsonEncode(Entry(c).toJson()),
    });
    return more;
  }

  @override
  Future<void> save(Contact c) async {
    final local = c.id.startsWith('local-');
    await _put(
      Entry(c, local: true, action: local ? ActionType.add : ActionType.update),
    );
    unawaited(flush());
  }

  @override
  Future<void> remove(String id) async {
    final old = _get(id);
    if (old == null) return;
    if (id.startsWith('local-')) {
      await box.delete(id);
    } else {
      await _put(
        Entry(
          old.person,
          local: true,
          deleted: true,
          action: ActionType.remove,
        ),
      );
    }
    unawaited(flush());
  }

  int get now => DateTime.now().millisecondsSinceEpoch;
  @override
  Future<void> flush({bool force = false}) async {
    if (!online || _closed) return;
    if (_busy) {
      _again = true;
      return;
    }
    _busy = true;
    _retry?.cancel();
    try {
      for (final snapshot in all) {
        if (!online || _closed) break;
        final id = snapshot.person.id;
        if (snapshot.action == null ||
            (!force && snapshot.due > now) ||
            _get(id) != snapshot) {
          continue;
        }
        Entry next;
        try {
          await remote.send(snapshot);
          next = Entry(snapshot.person, local: true, deleted: snapshot.deleted);
        } on Problem {
          final n = snapshot.attempts + 1;
          next = Entry(
            snapshot.person,
            action: snapshot.action,
            deleted: snapshot.deleted,
            local: true,
            attempts: n,
            due: now + 1000 * (1 << min(n, 8)),
          );
        }
        // An edit or deletion may have superseded this request during the await.
        if (!_closed && _get(id) == snapshot) await _put(next);
      }
    } finally {
      _busy = false;
      if (online && !_closed) {
        final due = all.where((e) => e.action != null).map((e) => e.due);
        if (_again || due.isNotEmpty) {
          final delay = _again ? 0 : max(0, due.reduce(min) - now);
          _again = false;
          _retry = Timer(Duration(milliseconds: delay), () => flush());
        }
      }
    }
  }

  Future<void> dispose() async {
    _closed = true;
    _retry?.cancel();
    await _links.cancel();
    await _watch.cancel();
    await _events.close();
  }
}
