import 'dart:math' show Random;

import 'package:flutter_test/flutter_test.dart';
import 'package:mm_lang_exam/src/ed25519.dart';
import 'package:mm_lang_exam/src/licence.dart';
import 'package:mm_lang_exam/src/sha512.dart';

void main() {
  group('SHA-512 FIPS vectors', () {
    test('abc and empty string', () {
      expect(
        hexEncode(sha512('abc'.codeUnits)),
        'ddaf35a193617abacc417349ae20413112e6fa4e89a97ea20a9eeee64b55d39a'
        '2192992a274fc1a836ba3c23a3feebbd454d4423643ce80e2a9ac94fa54ca49f',
      );
      expect(
        hexEncode(sha512(const [])),
        'cf83e1357eefb8bdf1542850d66d8007d620e4050b5715dc83f4a921d36ce9ce'
        '47d0d13c5d85f2b0ff8318d2877eec2f63b931bd47417a81a538327af927da3e',
      );
    });
  });

  group('Ed25519 RFC 8032 vectors', () {
    final seed = hexDecode(
      '9d61b19deffd5a60ba844af492ec2cc44449c5697b326919703bac031cae7f60',
    );
    final publicKey = hexDecode(
      'd75a980182b10ab7d54bfed3c964073a0ee172f3daa62325af021a68f707511a',
    );
    final signature = hexDecode(
      'e5564300c360ac729086e2cc806e828a84877f1eb8e5d974d873e06522490155'
      '5fb8821590a33bacc61e39701cf9b46bd25bf5f0595bbe24655141438e7a100b',
    );

    test('TEST 1: public key, sign, verify', () {
      expect(hexEncode(ed25519PublicKey(seed)), hexEncode(publicKey));
      expect(hexEncode(ed25519Sign(seed, const [])), hexEncode(signature));
      expect(ed25519Verify(publicKey, const [], signature), isTrue);
    });

    test('tampered message / signature / key rejected', () {
      expect(ed25519Verify(publicKey, const [1], signature), isFalse);
      final badSig = List<int>.of(signature)..[10] ^= 1;
      expect(ed25519Verify(publicKey, const [], badSig), isFalse);
      final badKey = List<int>.of(publicKey)..[0] ^= 1;
      expect(ed25519Verify(badKey, const [], signature), isFalse);
      expect(
        ed25519Verify(publicKey, const [], signature.sublist(0, 63)),
        isFalse,
      );
    });
  });

  group('signed device-bound licence keys', () {
    // Throwaway test seed (RFC vector) — NOT the production seed.
    final testSeed = hexDecode(
      '9d61b19deffd5a60ba844af492ec2cc44449c5697b326919703bac031cae7f60',
    );
    final testPub = ed25519PublicKey(testSeed);
    const deviceA = 'K7XF-H5CO-KCUW-UIQP';
    const deviceB = 'ABCD-EFGH-IJKL-MNOP';

    test('roundtrip per track + bundle, case/space tolerant', () {
      for (final scope in [
        LicenceScope.korea,
        LicenceScope.japan,
        LicenceScope.english,
        LicenceScope.china,
        LicenceScope.bundle,
      ]) {
        final key = buildLicenceKey(
          scope,
          'ABC12345',
          testSeed,
          deviceCode: deviceA,
        );
        expect(key, startsWith('MMLANG-${licenceScopeTag(scope)}-ABC12345-'));
        final check = checkLicenceKeyWith(key, testPub, deviceCode: deviceA);
        expect(check.verdict, LicenceVerdict.valid);
        expect(check.scope, scope);
        expect(check.serial, 'ABC12345');
        expect(check.entitlement!.scope, scope);
        // Lowercase / spaces / device code without dashes all tolerated.
        expect(
          checkLicenceKeyWith(
            '  ${key.toLowerCase()} ',
            testPub,
            deviceCode: 'k7xfh5cokcuwuiqp',
          ).scope,
          scope,
        );
      }
    });

    test('bundle unlocks all tracks; single track unlocks only itself', () {
      final bundle = buildLicenceKey(
        LicenceScope.bundle,
        'BNDL0001',
        testSeed,
        deviceCode: deviceA,
      );
      final bundleCheck = checkLicenceKeyWith(
        bundle,
        testPub,
        deviceCode: deviceA,
      );
      expect(bundleCheck.entitlement!.tracks, kLicenceTracks);
      for (final track in kLicenceTracks) {
        expect(scopeUnlocks(bundleCheck.scope, track), isTrue);
      }
      final korea = buildLicenceKey(
        LicenceScope.korea,
        'KOR00001',
        testSeed,
        deviceCode: deviceA,
      );
      final koreaScope = checkLicenceKeyWith(
        korea,
        testPub,
        deviceCode: deviceA,
      ).scope;
      expect(scopeUnlocks(koreaScope, 'korea'), isTrue);
      // Wrong track: a Korea key must not unlock the other tracks.
      for (final track in ['japan', 'english', 'china']) {
        expect(scopeUnlocks(koreaScope, track), isFalse);
      }
      expect(unlockedTracks(koreaScope), ['korea']);
      expect(unlockedTracks(LicenceScope.none), isEmpty);
    });

    test('key for another device rejected as wrongDevice', () {
      final key = buildLicenceKey(
        LicenceScope.bundle,
        'ABC12345',
        testSeed,
        deviceCode: deviceA,
      );
      final check = checkLicenceKeyWith(key, testPub, deviceCode: deviceB);
      expect(check.verdict, LicenceVerdict.wrongDevice);
      expect(check.scope, LicenceScope.none);
      expect(check.entitlement, isNull);
    });

    test('track, serial, device tag or signature tampering rejected', () {
      final key = buildLicenceKey(
        LicenceScope.korea,
        'ABC12345',
        testSeed,
        deviceCode: deviceA,
      );
      LicenceScope scopeOf(String k) =>
          checkLicenceKeyWith(k, testPub, deviceCode: deviceA).scope;
      // Wrong track: relabelling KOR as JPN/ALL breaks the signature.
      expect(scopeOf(key.replaceFirst('KOR', 'JPN')), LicenceScope.none);
      expect(scopeOf(key.replaceFirst('KOR', 'ALL')), LicenceScope.none);
      expect(
        scopeOf(key.replaceFirst('ABC12345', 'ABC12346')),
        LicenceScope.none,
      );
      final chars = key.split('');
      final last = chars.length - 1;
      chars[last] = chars[last] == 'A' ? 'B' : 'A';
      expect(scopeOf(chars.join()), LicenceScope.none);
      // Forging the device tag to match this device still fails signature:
      final other = buildLicenceKey(
        LicenceScope.bundle,
        'ABC12345',
        testSeed,
        deviceCode: deviceB,
      );
      final forged = other.replaceFirst(deviceTag(deviceB), deviceTag(deviceA));
      expect(scopeOf(forged), LicenceScope.none);
    });

    test('malformed, placeholder and foreign keys rejected', () {
      final key = buildLicenceKey(
        LicenceScope.bundle,
        'XYZ98765',
        testSeed,
        deviceCode: deviceA,
      );
      final otherPub = ed25519PublicKey(List<int>.filled(32, 7));
      expect(
        checkLicenceKeyWith(key, otherPub, deviceCode: deviceA).scope,
        LicenceScope.none,
      );
      for (final bad in [
        '',
        'hello',
        'MMLANG',
        'MMLANG-KOR',
        'MMLANG-XXX-ABC12345-${deviceTag(deviceA)}-AAAA',
        'MMLANG-KOR-ABC12345-SHORT-AAAA',
        'MMLANG-KOR-ABC12345-${deviceTag(deviceA)}-not*base32',
        'MMLANG-KOR-ABC12345-${deviceTag(deviceA)}-AAAA-BBBB',
        // Old placeholder checksum format must no longer verify.
        'MLE1-KOREA-TEST-1234',
        'MLE1-BUNDLE-TEST-ABCD',
        // Sibling-app key format must not verify here.
        'MMEXAM-ALL-ABC12345-${deviceTag(deviceA)}-AAAA-BBBB-CCCC-DDDD',
      ]) {
        expect(
          verifyLicenceKey(bad, deviceCode: deviceA),
          LicenceScope.none,
          reason: bad,
        );
      }
      // A key signed by the test seed must not verify against production.
      expect(verifyLicenceKey(key, deviceCode: deviceA), LicenceScope.none);
    });

    test('prices and buy contact', () {
      expect(priceMmkForScope(LicenceScope.korea), 19000);
      expect(priceMmkForScope(LicenceScope.china), 19000);
      expect(priceMmkForScope(LicenceScope.bundle), 49000);
      expect(priceMmkForScope(LicenceScope.none), 0);
      expect(kLicenceBuyTelegram, '@hidecard1');
      final msg = licenceBuyMessage(LicenceScope.bundle, deviceA);
      expect(msg, contains('49000'));
      expect(msg, contains(deviceA));
    });
  });

  group('device code', () {
    test('format/validation/tag', () {
      final code = formatDeviceCode(List<int>.generate(10, (i) => i * 17));
      expect(code.split('-').map((g) => g.length), [4, 4, 4, 4]);
      expect(isValidDeviceCode(code), isTrue);
      expect(isValidDeviceCode('nope'), isFalse);
      expect(deviceTag('K7XF-H5CO-KCUW-UIQP').length, 8);
      expect(
        deviceTag('K7XF-H5CO-KCUW-UIQP'),
        isNot(deviceTag('ABCD-EFGH-IJKL-MNOP')),
      );
      // Normalization: dashes/case do not change identity.
      expect(deviceTag('k7xfh5cokcuwuiqp'), deviceTag('K7XF-H5CO-KCUW-UIQP'));
    });

    test('generate + loadOrCreate persists a stable code', () async {
      final generated = generateDeviceCode(random: Random(42));
      expect(isValidDeviceCode(generated), isTrue);

      final store = MemoryDeviceCodeStore();
      final first = await loadOrCreateDeviceCode(store, random: Random(7));
      final second = await loadOrCreateDeviceCode(store, random: Random(99));
      expect(second, first);
      expect(await store.readDeviceCode(), first);

      // Corrupt stored value is replaced, valid one is normalized.
      final corrupt = MemoryDeviceCodeStore('garbage!!');
      final replaced = await loadOrCreateDeviceCode(corrupt, random: Random(7));
      expect(isValidDeviceCode(replaced), isTrue);
      final lower = MemoryDeviceCodeStore('k7xfh5cokcuwuiqp');
      expect(await loadOrCreateDeviceCode(lower), 'K7XF-H5CO-KCUW-UIQP');
    });

    test('base32 roundtrip', () {
      final bytes = List<int>.generate(64, (i) => (i * 37 + 11) % 256);
      expect(base32Decode(base32Encode(bytes)), bytes);
      expect(base32Decode('not*base32'), isNull);
    });
  });
}
