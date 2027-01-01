import 'dart:convert';
import 'dart:io';

import 'package:hive_ce/hive_ce.dart';
import 'package:nitrite/nitrite.dart';
import 'package:nitrite_hive_adapter/nitrite_hive_adapter.dart';
import 'package:test/test.dart';

// The fixtures under test/fixtures/hive_2_2_3 were written by
// nitrite_hive_adapter 3.3.2 on hive 2.2.3 (generator kept next to them as
// make_fixture.dart.txt). This test proves files from before the hive_ce
// switch still open, read, query through every index kind, and accept writes.

Directory _copyFixture(String name) {
  var src = Directory('test/fixtures/hive_2_2_3/$name');
  var dst = Directory.systemTemp.createTempSync('nitrite_legacy_$name');
  for (var f in src.listSync().whereType<File>()) {
    if (f.path.endsWith('.hive')) {
      f.copySync('${dst.path}/${f.uri.pathSegments.last}');
    }
  }
  return dst;
}

Future<Nitrite> _open(String path, HiveCipher? cipher) {
  var b = HiveModule.withConfig().path(path).crashRecovery(true);
  if (cipher != null) b = b.encryptionCipher(cipher);
  return Nitrite.builder()
      .loadModule(b.build())
      .fieldSeparator('.')
      .openOrCreate(username: 'legacy', password: 'secret');
}

void main() {
  for (var name in ['plain', 'aes', 'aes_app_key']) {
    test('opens a $name db written by hive 2.2.3', () async {
      var dir = _copyFixture(name);
      HiveCipher? cipher;
      if (name == 'aes') {
        cipher = HiveAesCipher(List<int>.generate(32, (i) => i));
      } else if (name == 'aes_app_key') {
        // Same path an app takes on upgrade: the key was made by
        // Hive.generateSecureKey(), kept as a base64 string in secure storage
        // (key.b64 stands in for it) and decoded on every launch.
        var stored = File('test/fixtures/hive_2_2_3/aes_app_key/key.b64')
            .readAsStringSync()
            .trim();
        cipher = HiveAesCipher(base64Url.decode(stored));
      }
      try {
        var db = await _open(dir.path, cipher);
        var col = await db.getCollection('people');

        expect(await col.size, 50);
        expect(await col.hasIndex(['email']), isTrue);
        expect(await col.hasIndex(['city', 'age']), isTrue);

        var one = await (await col.find(
                filter: where('email').eq('user7@example.com')))
            .first;
        expect(one['age'], 27);
        expect(one['city'], 'Pune');
        expect(one['joined'], DateTime.utc(2024, 1, 8));
        expect(one['tags'], ['t7', 'x']);
        expect(one['address.zip'], 700007);

        expect(await (await col.find(filter: where('age').eq(25))).length, 5);
        expect(
            await (await col.find(filter: where('bio').text('flutter'))).length,
            10);
        expect(
            await (await col.find(
                    filter: and(
                        [where('city').eq('Kolkata'), where('age').eq(24)])))
                .length,
            5);

        // still writable, unique index still enforced
        await col
            .insert(createDocument('email', 'new@example.com').put('age', 99));
        await expectLater(
            () => col.insert(createDocument('email', 'user1@example.com')),
            throwsA(isA<UniqueConstraintException>()));
        await db.close();

        // reopen after a hive_ce write
        db = await _open(dir.path, cipher);
        col = await db.getCollection('people');
        expect(await col.size, 51);
        await db.close();
      } finally {
        dir.deleteSync(recursive: true);
      }
    });
  }

  test('a key that differs by one byte is not read as valid data', () async {
    var dir = _copyFixture('aes_app_key');
    try {
      var stored = File('test/fixtures/hive_2_2_3/aes_app_key/key.b64')
          .readAsStringSync()
          .trim();
      var key = base64Url.decode(stored).toList();
      key[0] = key[0] ^ 1;
      Object? err;
      try {
        var db = await _open(dir.path, HiveAesCipher(key));
        var col = await db.getCollection('people');
        await col.size;
        await db.close();
      } catch (e) {
        err = e;
      }
      expect(err, isNotNull);
    } finally {
      dir.deleteSync(recursive: true);
    }
  });

  test('wrong cipher does not silently read the aes fixture', () async {
    var dir = _copyFixture('aes');
    try {
      Object? err;
      try {
        var db = await _open(dir.path, null);
        await db.close();
      } catch (e) {
        err = e;
      }
      expect(err, isNotNull);
    } finally {
      dir.deleteSync(recursive: true);
    }
  });
}
