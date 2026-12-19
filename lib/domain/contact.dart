import 'package:equatable/equatable.dart';

typedef Json = Map<String, dynamic>;

class Contact extends Equatable {
  final String id, name, email, phone, image, city, company, job;
  const Contact(
    this.id,
    this.name,
    this.email,
    this.phone, {
    this.image = '',
    this.city = '',
    this.company = '',
    this.job = '',
  });
  factory Contact.fromJson(Json j) {
    String field(dynamic v) => v?.toString().trim() ?? '';
    final address = j['address'], work = j['company'];
    return Contact(
      field(j['id']),
      [
        field(j['firstName']),
        field(j['lastName']),
      ].where((s) => s.isNotEmpty).join(' '),
      field(j['email']),
      field(j['phone']),
      image: field(j['image']),
      city: field(address?['city']),
      company: field(work?['name']),
      job: field(work?['title']),
    );
  }
  Json toJson() => {
    'id': id,
    'firstName': name.split(' ').first,
    'lastName': name.split(' ').skip(1).join(' '),
    'email': email,
    'phone': phone,
    'image': image,
    'address': {'city': city},
    'company': {'name': company, 'title': job},
  };
  Contact edit(String n, String e, String p) => Contact(
    id,
    n,
    e,
    p,
    image: image,
    city: city,
    company: company,
    job: job,
  );
  String get display => name.isEmpty ? 'Unnamed contact' : name;
  @override
  List<Object> get props => [id, name, email, phone, image, city, company, job];
}

enum ActionType { add, update, remove }

class Entry extends Equatable {
  final Contact person;
  final ActionType? action;
  final int attempts, due;
  final bool local, deleted;
  const Entry(
    this.person, {
    this.action,
    this.attempts = 0,
    this.due = 0,
    this.local = false,
    this.deleted = false,
  });
  String get status =>
      action == null
          ? 'Synced'
          : attempts > 0
          ? 'Failed'
          : 'Pending';
  Json toJson() => {
    'person': person.toJson(),
    'action': action?.name,
    'attempts': attempts,
    'due': due,
    'local': local,
    'deleted': deleted,
  };
  factory Entry.fromJson(Json j) => Entry(
    Contact.fromJson(j['person']),
    action: j['action'] == null ? null : ActionType.values.byName(j['action']),
    attempts: j['attempts'],
    due: j['due'],
    local: j['local'],
    deleted: j['deleted'],
  );
  @override
  List<Object?> get props => [person, action, attempts, due, local, deleted];
}

abstract interface class DirectoryRepository {
  List<Entry> get all;
  bool get online;
  Stream<void> get changes;
  Future<bool> fetch(String query, int skip);
  Future<void> save(Contact contact);
  Future<void> remove(String id);
  Future<void> flush({bool force = false});
}

String? validate(int i, String raw) {
  final s = raw.trim();
  if (i == 0 && s.isEmpty) return 'Enter a name';
  if (i == 1 && !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s.]{2,}$').hasMatch(s)) {
    return 'Enter a valid email address';
  }
  final count = s.replaceAll(RegExp(r'\D'), '').length;
  if (i == 2 &&
      (!RegExp(r'^\+?[\d ()-]+$').hasMatch(s) || count < 7 || count > 15)) {
    return 'Enter a phone number with 7–15 digits';
  }
  return null;
}
