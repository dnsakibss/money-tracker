import 'dart:convert';

import 'package:http/http.dart' as http;

import '../logic/language.dart';
import 'auth.dart';
import 'config.dart';
import 'record.dart';

/// The server has a newer change to one of the records.
class NewerOnline implements Exception {
  const NewerOnline();
}

/// The online copy of one account's records.
abstract interface class CloudStore {
  /// One page of records that reached the server after [cursor], oldest first.
  ///
  /// While [more] is true, the returned cursor asks for the next page. After
  /// that it is the place where the next sync starts.
  Future<({List<CloudRecord> records, String? cursor, bool more})> changes(
    Account account,
    String? cursor,
  );

  /// Stores all of [records], or none and throws [NewerOnline].
  Future<void> upload(Account account, List<CloudRecord> records);

  /// Deletes everything the account has stored.
  Future<void> deleteAll(Account account);
}

/// Stores records in Cloud Firestore, through its REST API, at
/// `users/{userId}/records/{recordId}`. firestore.rules guards them.
class FirestoreStore implements CloudStore {
  FirestoreStore(this._config, this._auth, this._client);

  static const _pageSize = 300;

  final CloudConfig _config;
  final AuthApi _auth;
  final http.Client _client;

  @override
  Future<({List<CloudRecord> records, String? cursor, bool more})> changes(
    Account account,
    String? cursor,
  ) async {
    // The cursor is the time and the name of the last record that was read.
    final at = cursor == null ? null : jsonDecode(cursor) as List<Object?>;
    final (rows, readAt) = await _query(account, {
      'orderBy': [
        {
          'field': {'fieldPath': 'syncedAt'},
        },
        {
          'field': {'fieldPath': '__name__'},
        },
      ],
      if (at != null)
        'startAt': {
          'values': [
            {'timestampValue': at[0]},
            if (at[1] != null) {'referenceValue': at[1]},
          ],
          // With a name, start after that record. With a time only, start at it.
          'before': at[1] == null,
        },
      'limit': _pageSize,
    });
    final records = <CloudRecord>[];
    String? next = cursor;
    for (final document in rows) {
      final name = document['name']! as String;
      final fields = document['fields'] as Map<String, Object?>? ?? const {};
      final syncedAt = (fields['syncedAt'] as Map?)?['timestampValue'];
      if (syncedAt != null) next = jsonEncode([syncedAt, name]);
      final record = _decode(name.split('/').last, fields);
      if (record != null) records.add(record);
    }
    final more = rows.length == _pageSize;
    return (
      records: records,
      cursor: more ? next : _resumeAt(next, readAt),
      more: more,
    );
  }

  /// Where the next sync starts after one that read up to [last].
  ///
  /// Two phones can upload at the same moment, and the record with the earlier
  /// time can arrive later. So the newest two minutes are read once more.
  static String? _resumeAt(String? last, DateTime readAt) {
    if (last == null) return null;
    final time = DateTime.parse((jsonDecode(last) as List).first as String);
    final settled = readAt.subtract(const Duration(minutes: 2));
    if (!time.isAfter(settled)) return last;
    return jsonEncode([settled.toUtc().toIso8601String(), null]);
  }

  @override
  Future<void> upload(Account account, List<CloudRecord> records) =>
      _commit(account, [
        for (final r in records)
          {
            'update': {
              'name': _config.recordName(account.userId, r.id),
              'fields': _encode(r),
            },
            'updateTransforms': [
              {'fieldPath': 'syncedAt', 'setToServerValue': 'REQUEST_TIME'},
            ],
          },
      ]);

  @override
  Future<void> deleteAll(Account account) async {
    while (true) {
      final (rows, _) = await _query(account, {'limit': _pageSize});
      if (rows.isEmpty) return;
      await _commit(account, [
        for (final document in rows) {'delete': document['name']},
      ]);
    }
  }

  /// The documents that match, and the server's time when it read them.
  Future<(List<Map<String, Object?>>, DateTime)> _query(
    Account account,
    Map<String, Object?> query,
  ) async {
    final response = await _post(account, '/users/${account.userId}:runQuery', {
      'structuredQuery': {
        'from': [
          {'collectionId': 'records'},
        ],
        ...query,
      },
    });
    if (response.statusCode != 200) throw _problem(response);
    final rows = jsonDecode(utf8.decode(response.bodyBytes)) as List;
    return (
      [
        for (final row in rows)
          if (row case {'document': final Map<String, Object?> document})
            document,
      ],
      DateTime.parse((rows.last as Map)['readTime'] as String),
    );
  }

  Future<void> _commit(Account account, List<Object?> writes) async {
    final response = await _post(account, ':commit', {'writes': writes});
    // The rules refuse a change that is older than what is stored.
    if (response.statusCode == 403) throw const NewerOnline();
    if (response.statusCode != 200) throw _problem(response);
  }

  Future<http.Response> _post(
    Account account,
    String path,
    Map<String, Object?> body,
  ) async {
    Future<http.Response> send() async {
      final token = await _auth.token(account);
      return online(
        () => _client.post(
          _config.firestore(path),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(body),
        ),
      );
    }

    final response = await send();
    if (response.statusCode != 401) return response;
    _auth.forgetToken();
    return send();
  }

  static CloudException _problem(http.Response response) =>
      switch (response.statusCode) {
        401 => SignInExpired(),
        403 => CloudException(
          tr(
            'This account may not read its entries.',
            'এই অ্যাকাউন্ট থেকে এন্ট্রি পড়া যাচ্ছে না।',
          ),
        ),
        429 => CloudException(
          tr(
            'The free daily limit is used up. Syncing continues tomorrow.',
            'আজকের ফ্রি সীমা শেষ। আগামীকাল আবার সিঙ্ক হবে।',
          ),
        ),
        _ => CloudException(
          tr(
            'The server had a problem. Try again later.',
            'সার্ভারে সমস্যা হয়েছে। পরে আবার চেষ্টা করুন।',
          ),
        ),
      };

  static Map<String, Object?> _encode(CloudRecord r) => {
    'updatedAt': {'integerValue': '${r.updatedAt}'},
    'deleted': {'booleanValue': r.deleted},
    for (final MapEntry(:key, :value) in r.data.entries)
      key: switch (value) {
        final int v => {'integerValue': '$v'},
        final bool v => {'booleanValue': v},
        _ => {'stringValue': '$value'},
      },
  };

  static CloudRecord? _decode(String id, Map<String, Object?> fields) {
    final data = <String, Object?>{
      for (final MapEntry(:key, :value) in fields.entries)
        key: switch (value) {
          {'integerValue': final Object v} => int.tryParse('$v'),
          {'booleanValue': final bool v} => v,
          {'stringValue': final String v} => v,
          _ => null,
        },
    };
    final updatedAt = data.remove('updatedAt');
    final deleted = data.remove('deleted');
    data.remove('syncedAt');
    if (updatedAt is! int || deleted is! bool) return null;
    return CloudRecord(
      id: id,
      updatedAt: updatedAt,
      deleted: deleted,
      data: data,
    );
  }
}
