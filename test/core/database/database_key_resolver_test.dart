import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/core/database/database_locked_exception.dart';
import 'package:monatiza/core/database/database_providers.dart';

void main() {
  const existingKey = 'ab12cd34';

  group('resolveDatabaseKey', () {
    test('fresh install (no key, no database): creates a key', () async {
      var created = false;
      final key = await resolveDatabaseKey(
        readKey: () async => null,
        createKey: () async {
          created = true;
          return 'new-key';
        },
        databaseExists: () async => false,
      );
      expect(key, 'new-key');
      expect(created, isTrue);
    });

    test('key and database present: returns the stored key, creates nothing',
        () async {
      var created = false;
      final key = await resolveDatabaseKey(
        readKey: () async => existingKey,
        createKey: () async {
          created = true;
          return 'new-key';
        },
        databaseExists: () async => true,
      );
      expect(key, existingKey);
      expect(created, isFalse, reason: 'must not overwrite an existing key');
    });

    test('database exists but key is missing: locks, never creates a key',
        () async {
      var created = false;
      await expectLater(
        resolveDatabaseKey(
          readKey: () async => null,
          createKey: () async {
            created = true;
            return 'new-key';
          },
          databaseExists: () async => true,
        ),
        throwsA(isA<DatabaseLockedException>()),
      );
      expect(created, isFalse, reason: 'would brick the existing data');
    });

    test('read error: locks and never writes; a correct retry returns the same '
        'key', () async {
      var created = false;
      var failNext = true;
      Future<String?> readKey() async {
        if (failNext) {
          failNext = false; // transient: only the first read fails
          throw Exception('transient decrypt error');
        }
        return existingKey;
      }

      Future<String> createKey() async {
        created = true;
        return 'new-key';
      }

      // First attempt: the read throws → locked, nothing created.
      await expectLater(
        resolveDatabaseKey(
          readKey: readKey,
          createKey: createKey,
          databaseExists: () async => true,
        ),
        throwsA(isA<DatabaseLockedException>()),
      );
      expect(created, isFalse);

      // Retry after the error clears: the same key is returned, still no new
      // key written.
      final key = await resolveDatabaseKey(
        readKey: readKey,
        createKey: createKey,
        databaseExists: () async => true,
      );
      expect(key, existingKey);
      expect(created, isFalse);
    });
  });
}
