import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../domain/contact.dart';

enum ContactSort { name, reverseName, city }

class ViewState {
  final List<Entry> rows;
  final bool online, busy, more, error;
  final int failed, pending;
  const ViewState(
    this.rows,
    this.online,
    this.busy,
    this.more,
    this.error,
    this.failed,
    this.pending,
  );
}

class Book extends Cubit<ViewState> {
  final DirectoryRepository repo;
  late final StreamSubscription<void> _subscription;
  Timer? _timer;
  String query = '';
  ContactSort sort = ContactSort.name;
  void chooseSort(ContactSort value) {
    sort = value;
    _publish();
  }

  int _generation = 0, _skip = 0;
  bool busy = false, more = true, error = false;
  Book(this.repo)
    : super(ViewState(const [], repo.online, false, true, false, 0, 0)) {
    _subscription = repo.changes.listen((_) {
      if (!state.online && repo.online) {
        refresh();
        return;
      }
      if (!repo.online) {
        _generation++;
        busy = false;
        error = false;
      }
      _publish();
    });
    refresh();
  }
  void _publish() {
    if (isClosed) return;
    final records = repo.all;
    final rows =
        records
            .where(
              (e) =>
                  !e.deleted &&
                  [
                    e.person.name,
                    e.person.email,
                  ].any((v) => v.toLowerCase().contains(query.toLowerCase())),
            )
            .toList();
    rows.sort((a, b) {
      final name = a.person.display.toLowerCase().compareTo(
        b.person.display.toLowerCase(),
      );
      if (sort == ContactSort.reverseName) return -name;
      if (sort == ContactSort.city) {
        if (a.person.city.isEmpty != b.person.city.isEmpty) {
          return a.person.city.isEmpty ? 1 : -1;
        }
        final city = a.person.city.toLowerCase().compareTo(
          b.person.city.toLowerCase(),
        );
        if (city != 0) return city;
      }
      return name;
    });
    emit(
      ViewState(
        rows,
        repo.online,
        busy,
        more,
        error,
        records.where((e) => e.attempts > 0).length,
        records.where((e) => e.action != null).length,
      ),
    );
  }

  void search(String text) {
    _timer?.cancel();
    _generation++;
    _timer = Timer(const Duration(milliseconds: 350), () {
      query = text.trim();
      refresh();
    });
  }

  Future<void> refresh() async {
    _generation++;
    _skip = 0;
    more = true;
    busy = false;
    error = false;
    await next();
  }

  Future<void> next() async {
    if (busy || !more) return;
    if (!repo.online) {
      _publish();
      return;
    }
    final ticket = _generation;
    busy = true;
    error = false;
    _publish();
    try {
      final result = await repo.fetch(query, _skip);
      if (isClosed || ticket != _generation) return;
      more = result;
      _skip += 20;
    } catch (_) {
      if (ticket == _generation) error = true;
    } finally {
      if (ticket == _generation) {
        busy = false;
        _publish();
      }
    }
  }

  Future<void> retry() async {
    await repo.flush(force: true);
    if (error) await next();
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    _generation++;
    _subscription.cancel();
    return super.close();
  }
}
