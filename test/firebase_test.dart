@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:money_tracker/cloud/auth.dart';
import 'package:money_tracker/cloud/config.dart';
import 'package:money_tracker/cloud/record.dart';
import 'package:money_tracker/cloud/store.dart';
import 'package:money_tracker/data/database.dart';
import 'package:money_tracker/logic/month.dart';
import 'package:money_tracker/state/cloud.dart';
import 'package:money_tracker/state/providers.dart';

// Needs the Firebase emulator, see README.md:
//   firebase emulators:exec --project demo-money --only auth,firestore \
//     "FIREBASE_EMULATOR=127.0.0.1 flutter test test/firebase_test.dart"
final _host = Platform.environment['FIREBASE_EMULATOR'] ?? '';
final _config = CloudConfig(
  projectId: 'demo-money',
  apiKey: 'fake',
  googleClientId: 'client',
  emulatorHost: _host,
);

final _dec = Month(2026, 12);
final _day = DateTime(2026, 12, 5);
const _password = 'long enough 1';
var _next = DateTime.now().microsecondsSinceEpoch;
String _email() => 'test${_next++}@example.com';

/// A token like Google's. The emulator accepts it unsigned.
String _googleToken(String email) {
  String part(Object json) =>
      base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
  return '${part({'alg': 'none', 'typ': 'JWT'})}.${part({'iss': 'https://accounts.google.com', 'sub': email, 'email': email, 'email_verified': true, 'aud': 'client'})}.';
}

class _Phone {
  _Phone() {
    container = ProviderContainer(
      overrides: [
        cloudConfigProvider.overrideWithValue(_config),
        databaseProvider.overrideWithValue(db),
      ],
    );
    container.listen(cloudProvider, (_, _) {});
  }

  final db = AppDatabase(NativeDatabase.memory());
  late final ProviderContainer container;
  Cloud get cloud => container.read(cloudProvider.notifier);
  CloudState get state => container.read(cloudProvider);

  Future<List<int>> amounts() async => [
    for (final e in await db.watchEntries(_dec, _dec).first) e.amount,
  ];

  Future<void> sync() async {
    await cloud.sync();
    expect(state.problem, isNull);
  }

  Future<void> close() async {
    container.dispose();
    await db.close();
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final client = http.Client();
  late AuthApi auth;
  late FirestoreStore store;

  setUp(() {
    auth = AuthApi(_config, client);
    store = FirestoreStore(_config, auth, client);
  });

  _Phone phone() {
    final phone = _Phone();
    addTearDown(phone.close);
    return phone;
  }

  Future<int> write(
    Account by,
    String userId,
    String id, [
    Map<String, Object?> extra = const {},
    Map<String, Object?>? transform,
  ]) async {
    final response = await client.post(
      _config.firestore(':commit'),
      headers: {'Authorization': 'Bearer ${await auth.token(by)}'},
      body: jsonEncode({
        'writes': [
          {
            'update': {
              'name': _config.recordName(userId, id),
              'fields': {
                'updatedAt': {'integerValue': '1'},
                'deleted': {'booleanValue': false},
                ...extra,
              },
            },
            'updateTransforms': [
              transform ??
                  {'fieldPath': 'syncedAt', 'setToServerValue': 'REQUEST_TIME'},
            ],
          },
        ],
      }),
    );
    return response.statusCode;
  }

  group('with the emulator', skip: _host.isEmpty ? 'No emulator' : false, () {
    test('nobody else can read, change or delete an account', () async {
      final owner = await auth.signUp(_email(), _password);
      expect(await write(owner, owner.userId, 'e:1'), 200);

      final other = await auth.signUp(_email(), _password);
      expect(await write(other, owner.userId, 'e:1'), 403);
      expect(await write(other, owner.userId, 'e:2'), 403);
      final headers = {'Authorization': 'Bearer ${await auth.token(other)}'};
      final path = '/users/${owner.userId}/records';
      for (final h in [headers, <String, String>{}]) {
        final list = await client.get(_config.firestore(path), headers: h);
        final get = await client.get(
          _config.firestore('$path/e:1'),
          headers: h,
        );
        final delete = await client.delete(
          _config.firestore('$path/e:1'),
          headers: h,
        );
        expect([
          list.statusCode,
          get.statusCode,
          delete.statusCode,
        ], everyElement(403));
      }
      expect((await store.changes(owner, null)).records, hasLength(1));
    });

    test('the rules refuse other data and older changes', () async {
      final me = await auth.signUp(_email(), _password);
      Future<int> put(String id, [Map<String, Object?> extra = const {}]) =>
          write(me, me.userId, id, extra);
      expect(await put('z:1'), 403);
      expect(
        await put('e:1', {
          'junk': {'stringValue': 'x'},
        }),
        403,
      );
      expect(
        await put('e:1', {
          'note': {'stringValue': 'x' * 1001},
        }),
        403,
      );
      expect(
        await put('e:1', {
          'updatedAt': {'stringValue': '1'},
        }),
        403,
      );
      expect(
        await put('e:1', {
          'updatedAt': {'integerValue': '5'},
        }),
        200,
      );
      expect(
        await put('e:1', {
          'updatedAt': {'integerValue': '4'},
        }),
        403,
      );
      expect(
        await put('e:1', {
          'updatedAt': {'integerValue': '5'},
        }),
        200,
      );
      await expectLater(
        store.upload(me, [const CloudRecord(id: 'e:1', updatedAt: 3)]),
        throwsA(isA<NewerOnline>()),
      );
    });

    test('pages through many records and then finds nothing new', () async {
      final me = await auth.signUp(_email(), _password);
      for (var start = 0; start < 700; start += 200) {
        await store.upload(me, [
          for (var i = start; i < start + 200 && i < 700; i++)
            CloudRecord(id: 'e:$i', updatedAt: 1, data: {'paisa': i}),
        ]);
      }
      final seen = <String>{};
      String? cursor;
      var pages = 0;
      while (true) {
        final page = await store.changes(me, cursor);
        seen.addAll(page.records.map((r) => r.id));
        cursor = page.cursor;
        pages++;
        if (!page.more) break;
      }
      expect((seen.length, pages), (700, 3));
      // Recent ones are read again, in case one arrived late.
      expect((await store.changes(me, cursor)).records, isNotEmpty);
      await store.deleteAll(me);
      expect((await store.changes(me, null)).records, isEmpty);
    });

    test('a phone with entries signs up, and another one signs in', () async {
      final email = _email();
      final one = phone();
      await one.db.addEntry(amount: 100, categoryId: 1, day: _day);
      await one.cloud.signUp(email, _password);
      await one.sync();

      final two = phone();
      await two.db.addEntry(amount: 200, categoryId: 2, day: _day);
      await expectLater(
        two.cloud.signIn(email, 'wrong password'),
        throwsA(isA<CloudException>()),
      );
      await two.cloud.signIn(email, _password);
      await two.sync();
      await one.sync();
      expect(await one.amounts(), unorderedEquals([100, 200]));
      expect(await two.amounts(), unorderedEquals([100, 200]));

      // Changes go up by themselves.
      await one.db.addEntry(amount: 300, categoryId: 1, day: _day);
      await Future<void>.delayed(const Duration(seconds: 4));
      await two.sync();
      expect(await two.amounts(), unorderedEquals([100, 200, 300]));

      // Another person's account can't mix with these entries.
      await expectLater(
        two.cloud.signUp(_email(), _password),
        throwsA(isA<CloudException>()),
      );

      await two.cloud.signOut();
      expect(two.state.account, isNull);
      expect(await two.amounts(), isEmpty);
      await two.cloud.signIn(email, _password);
      await two.sync();
      expect(await two.amounts(), hasLength(3));

      await one.cloud.deleteAccount();
      expect(one.state.account, isNull);
      expect(await one.amounts(), hasLength(3));
      await expectLater(
        phone().cloud.signIn(email, _password),
        throwsA(isA<CloudException>()),
      );
    });

    test('Google sign-in reaches the same account each time', () async {
      final email = _email();
      final first = await auth.signInWithGoogle(_googleToken(email));
      final again = await auth.signInWithGoogle(_googleToken(email));
      expect((first.email, again.userId), (email, first.userId));
    });

    test('an ended session is reported', () async {
      await expectLater(
        auth.token(
          const Account(userId: 'x', email: '', refreshToken: 'nonsense'),
        ),
        throwsA(isA<SignInExpired>()),
      );
    });
  });

  test('without internet it says so', () async {
    const offline = CloudConfig(
      projectId: 'x',
      apiKey: 'x',
      googleClientId: 'x',
      emulatorHost: '127.0.0.2',
    );
    await expectLater(
      AuthApi(offline, client).signIn('a@b.c', 'x'),
      throwsA(isA<NoConnection>()),
    );
  });
}
