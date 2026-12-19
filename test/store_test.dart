import 'dart:async';
import 'dart:io' as io;
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:orbit/data/api.dart';
import 'package:orbit/data/store.dart';
import 'package:orbit/domain/contact.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const sample = Contact('1', 'Jo', 'jo@mail.org', '123456789');
const draft = Contact('local-a', 'Ada', 'ada@mail.org', '123456789');

class FakeApi implements Remote {
  final sent = <Entry>[];
  bool broken = false;
  Completer<void>? gate;
  @override
  Future<(List<Contact>, bool)> page(String q, int skip) async => (
    [sample],
    false,
  );
  @override
  Future<void> send(Entry e) async {
    sent.add(e);
    if (broken) throw Problem.server;
    await gate?.future;
  }
}

void main() {
  late Store store;
  late FakeApi api;
  late StreamController<bool> link;
  late io.Directory dir;
  late Box<String> box;
  setUp(() async {
    dir = await io.Directory.systemTemp.createTemp();
    box = await Hive.openBox<String>('contacts', path: dir.path);
    api = FakeApi();
    link = StreamController<bool>.broadcast();
    store = Store(box, api, link.stream);
  });
  tearDown(() async {
    await store.dispose();
    await link.close();
    await box.close();
    await dir.delete(recursive: true);
  });
  test(
    'offline create and edit collapse, then delete cancels the add',
    () async {
      await expectLater(store.fetch('', 0), throwsA(Problem.offline));
      await store.save(draft);
      await store.save(draft.edit('Ana', draft.email, draft.phone));
      expect(store.all.single.person.name, 'Ana');
      expect(store.all.single.status, 'Pending');
      await store.remove(draft.id);
      expect(store.all, isEmpty);
      expect(api.sent, isEmpty);
    },
  );
  test('reconnect drains a durable record after reopening Hive', () async {
    await store.save(draft);
    await store.dispose();
    await box.close();
    box = await Hive.openBox<String>('contacts', path: dir.path);
    store = Store(box, api, link.stream);
    final done = store.changes.firstWhere(
      (_) => store.all.single.status == 'Synced',
    );
    link.add(true);
    await done.timeout(const Duration(seconds: 3));
    expect(api.sent.single.action, ActionType.add);
  });
  test('edit then delete survives refresh and only sends delete', () async {
    await store.save(sample);
    await store.remove('1');
    store.online = true;
    await store.flush();
    await store.fetch('', 0);
    expect(api.sent.single.action, ActionType.remove);
    expect(store.all.single.deleted, isTrue);
  });
  test('failure schedules backoff and explicit retry succeeds', () async {
    await store.save(sample);
    api.broken = true;
    store.online = true;
    await store.flush();
    expect(store.all.single.status, 'Failed');
    expect(store.all.single.due, greaterThan(store.now));
    await store.flush();
    expect(api.sent.length, 1);
    api.broken = false;
    await store.flush(force: true);
    expect(store.all.single.status, 'Synced');
  });
  test('stale network acknowledgement cannot erase newer edit', () async {
    await store.save(sample);
    store.online = true;
    api.gate = Completer();
    final flushing = store.flush();
    await store.save(sample.edit('Joy', sample.email, sample.phone));
    store.online = false;
    api.gate!.complete();
    await flushing;
    expect(store.all.single.person.name, 'Joy');
    expect(store.all.single.action, ActionType.update);
  });
  test(
    'API encodes query and maps malformed and unsuccessful responses',
    () async {
      final remote = Api(
        MockClient((req) async {
          if (req.method == 'DELETE') return http.Response('', 503);
          expect(req.url.queryParameters['q'], 'a+b');
          return http.Response('{"users":[{"id":1}],"total":2}', 200);
        }),
      );
      final (rows, more) = await remote.page('a+b', 0);
      expect(rows.single.display, 'Unnamed contact');
      expect(more, isTrue);
      await expectLater(
        remote.send(const Entry(sample, action: ActionType.remove)),
        throwsA(Problem.server),
      );
      await expectLater(
        Api(MockClient((_) async => http.Response('bad', 200))).page('', 0),
        throwsA(Problem.format),
      );
    },
  );
}
