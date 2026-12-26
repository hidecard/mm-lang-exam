import 'dart:convert' show utf8;
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mm_lang_exam_admin/main.dart';
import 'package:mm_lang_exam_admin/src/ed25519.dart';
import 'package:mm_lang_exam_admin/src/licence.dart';
import 'package:mm_lang_exam_admin/src/pin.dart';
import 'package:mm_lang_exam_admin/src/sha512.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => Directory.systemTemp.path,
        );
  });

  test('SHA-512 abc FIPS vector', () {
    expect(
      hexEncode(sha512(utf8.encode('abc'))),
      'ddaf35a193617abacc417349ae20413112e6fa4e89a97ea20a9eeee64b55d39a'
      '2192992a274fc1a836ba3c23a3feebbd454d4423643ce80e2a9ac94fa54ca49f',
    );
  });

  test('RFC 8032 TEST 1', () {
    final seed = hexDecode(
      '9d61b19deffd5a60ba844af492ec2cc44449c5697b326919703bac031cae7f60',
    );
    expect(
      hexEncode(ed25519PublicKey(seed)),
      'd75a980182b10ab7d54bfed3c964073a0ee172f3daa62325af021a68f707511a',
    );
    expect(
      hexEncode(ed25519Sign(seed, const [])),
      'e5564300c360ac729086e2cc806e828a84877f1eb8e5d974d873e06522490155'
      '5fb8821590a33bacc61e39701cf9b46bd25bf5f0595bbe24655141438e7a100b',
    );
  });

  test('issue -> verify roundtrip per track/bundle, wrong device, tamper', () {
    final seed = hexDecode(
      '00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff',
    );
    final pub = ed25519PublicKey(seed);
    for (final scope in [
      LicenceScope.korea,
      LicenceScope.japan,
      LicenceScope.english,
      LicenceScope.china,
      LicenceScope.bundle,
    ]) {
      final key = buildLicenceKey(
        scope,
        'TEST1234',
        seed,
        deviceCode: 'K7XF-H5CO-KCUW-UIQP',
      );
      final ok = checkLicenceKeyWith(
        key,
        pub,
        deviceCode: 'K7XF-H5CO-KCUW-UIQP',
      );
      expect(ok.ok, isTrue);
      expect(ok.scope, scope);
      expect(
        checkLicenceKeyWith(
          key,
          pub,
          deviceCode: 'AAAA-BBBB-CCCC-DDDD',
        ).verdict,
        LicenceVerdict.wrongDevice,
      );
      expect(
        checkLicenceKeyWith(
          key.replaceFirst('TEST1234', 'TEST1235'),
          pub,
          deviceCode: 'K7XF-H5CO-KCUW-UIQP',
        ).verdict,
        LicenceVerdict.invalid,
      );
    }
    // Prices the admin UI pre-fills.
    expect(priceMmkForScope(LicenceScope.korea), 25000);
    expect(priceMmkForScope(LicenceScope.bundle), 69000);
  });

  test('seed hex parsing (paste/file content)', () {
    final hex = 'ab' * 32;
    expect(parseSeedHex(hex), hasLength(32));
    expect(parseSeedHex('  ${hex.toUpperCase()}\n'), hasLength(32));
    expect(parseSeedHex('ab' * 31), isNull);
    expect(parseSeedHex('zz' * 32), isNull);
    expect(parseSeedHex(''), isNull);
  });

  test('PIN record hash/verify + lockout schedule', () {
    final record = createPinRecord('1234', salt: List<int>.filled(16, 3));
    expect(record.verify('1234'), isTrue);
    expect(record.verify('1235'), isFalse);
    expect(record.verify('12'), isFalse);
    expect(isValidPin('1234'), isTrue);
    expect(isValidPin('1234567'), isFalse);
    expect(pinLockoutSeconds(2), 0);
    expect(pinLockoutSeconds(3), 1);
    expect(pinLockoutSeconds(20), 30);
    // JSON roundtrip keeps verification working, PIN itself never stored.
    final restored = PinRecord.fromJson(record.toJson());
    expect(restored.verify('1234'), isTrue);
    expect(record.toJson().values.join(), isNot(contains('1234')));
  });

  test('sales CSV export/import roundtrip with price + escaping', () {
    final sales = [
      Sale(
        date: '2026-12-25T07:00:00',
        serial: 'ABC12345',
        scope: 'ALL',
        deviceCode: 'K7XF-H5CO-KCUW-UIQP',
        priceMmk: 69000,
        buyer: 'A "B", Jr',
        note: 'KBZPay',
        key: 'MMLANG-ALL-ABC12345-XXXX-YYYY',
      ),
      Sale(
        date: '2026-12-25T08:00:00',
        serial: 'KOR00001',
        scope: 'KOR',
        deviceCode: 'ABCD-EFGH-IJKL-MNOP',
        priceMmk: 25000,
        buyer: 'Mg Mg',
        note: '',
        key: 'MMLANG-KOR-KOR00001-XXXX-YYYY',
      ),
    ];
    final csv = salesCsv(sales);
    expect(
      csv.split('\n').first,
      'date,serial,track,device_code,price_mmk,buyer,note,key',
    );
    expect(csv, contains('"A ""B"", Jr"'));
    final parsed = parseSalesCsv(csv);
    expect(parsed, hasLength(2));
    expect(parsed[0].buyer, 'A "B", Jr');
    expect(parsed[0].priceMmk, 69000);
    expect(parsed[1].scope, 'KOR');
    expect(parsed[1].priceMmk, 25000);
    expect(parseSalesCsv(''), isEmpty);
  });

  test('sale JSON roundtrip + csv filename', () {
    final sale = Sale(
      date: '2026-12-25T07:00:00',
      serial: 'ABC12345',
      scope: 'JPN',
      deviceCode: 'K7XF-H5CO-KCUW-UIQP',
      priceMmk: 25000,
      buyer: 'Buyer',
      note: 'note',
      key: 'MMLANG-JPN-...',
    );
    final restored = Sale.fromJson(sale.toJson());
    expect(restored.priceMmk, 25000);
    expect(restored.scope, 'JPN');
    expect(
      csvFilename(DateTime(2026, 12, 25)),
      'mm-lang-exam-sales-20261225.csv',
    );
    expect(randomSerial(), matches(RegExp(r'^[A-Z2-9]{8}$')));
  });

  testWidgets('PIN setup screen shows first, then issue page', (tester) async {
    await tester.pumpWidget(const AdminApp());
    // _load() does real file IO (PIN file check) — let it finish.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump();
    // No stored PIN in the test env: setup screen.
    expect(find.byIcon(Icons.lock_outline), findsWidgets);
    expect(find.text('PIN သတ်မှတ်'), findsOneWidget);
  });

  testWidgets('locked screen rejects wrong PIN, accepts right PIN', (
    tester,
  ) async {
    final record = createPinRecord('2468', salt: List<int>.filled(16, 9));
    await tester.pumpWidget(AdminApp(initialPinRecord: record));
    await tester.pump();
    expect(find.text('ဖွင့်ပါ'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '1111');
    await tester.tap(find.text('ဖွင့်ပါ'));
    await tester.pump();
    expect(find.text('ဖွင့်ပါ'), findsOneWidget); // still locked
    await tester.enterText(find.byType(TextField).first, '2468');
    await tester.tap(find.text('ဖွင့်ပါ'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Key အသစ် ထုတ်ရန်'), findsOneWidget);
  });
}
