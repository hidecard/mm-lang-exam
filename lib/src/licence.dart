/// Ed25519 signed, DEVICE-BOUND licence keys (1 device = 1 key).
///
/// Key format:
///   `MMLANG-<KOR|JPN|ENG|CHN|ALL>-<SERIAL8>-<DEV8>-<base32 signature, grouped by 4>`
/// DEV8 is the first 8 base32 chars of SHA-512(device code); the signature
/// is Ed25519 over the UTF-8 message
///   `"MMLANG|v1|<KOR|JPN|ENG|CHN|ALL>|<SERIAL8>|<sha512(device code) hex, 32 chars>"`
/// made with Smith's private seed (offline only, never in this repo/app;
/// held at ~/workspace/mm-lang-exam/private/licence-seed.hex on Smith's
/// machine and imported into tools/admin_app to issue keys).
/// The app shows a stable Device code (persisted random ID — reinstalling
/// the app generates a NEW code, so a key must be re-issued after reinstall;
/// no hardware fingerprinting). Buyer sends the Device code to Smith on
/// Telegram (@hidecard1), who issues a key bound to it; the key verifies
/// only on that device.
///
/// Prices: 19,000 MMK per track (korea/japan/english/china), 49,000 MMK
/// for the ALL bundle. Old placeholder keys (`MLE1-...` checksum format,
/// none sold) no longer verify. An invalid / tampered / wrong-device key
/// keeps the user on free core, data untouched.
///
/// This file is copied verbatim into tools/admin_app/lib/src/licence.dart
/// (same pattern as Mm Exam / Mm Code / Mm Shop) — keep the two in sync.
/// Pure Dart (vendored ed25519.dart + sha512.dart), no pub dependencies,
/// fully offline. Verification is synchronous.
library;

import 'dart:convert' show utf8;
import 'dart:math' show Random;

import 'ed25519.dart';
import 'sha512.dart';

/// Entitlement scopes. Names/order match the persisted `licence` value the
/// placeholder scheme already stored, so old saves keep parsing (their keys
/// simply stop verifying and must be re-entered / re-issued).
enum LicenceScope { none, korea, japan, english, china, bundle }

/// Track ids in display order.
const kLicenceTracks = ['korea', 'japan', 'english', 'china'];

const kPricePerTrackMmk = 19000;
const kPriceBundleMmk = 49000;

/// Where buyers send their Device code to buy a key.
const kLicenceBuyTelegram = '@hidecard1';
const kLicenceBuyTelegramUrl = 'https://t.me/hidecard1';

/// Mm Lang Exam licence public key (Ed25519, 32 bytes hex).
/// Generated 2026-12-25; private seed held by Smith outside this repo.
const licencePublicKeyHex =
    '4b2cc37c3794c0eb965788941056dbf65f8be7d1b74adef836c5248a15202cc6';

const _base32Alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';

/// Short tag embedded in the key text for [scope] ('' for none).
String licenceScopeTag(LicenceScope scope) => switch (scope) {
  LicenceScope.korea => 'KOR',
  LicenceScope.japan => 'JPN',
  LicenceScope.english => 'ENG',
  LicenceScope.china => 'CHN',
  LicenceScope.bundle => 'ALL',
  LicenceScope.none => '',
};

LicenceScope licenceScopeFromTag(String tag) => switch (tag) {
  'KOR' => LicenceScope.korea,
  'JPN' => LicenceScope.japan,
  'ENG' => LicenceScope.english,
  'CHN' => LicenceScope.china,
  'ALL' => LicenceScope.bundle,
  _ => LicenceScope.none,
};

/// List price in MMK for [scope] (0 for none).
int priceMmkForScope(LicenceScope scope) => switch (scope) {
  LicenceScope.none => 0,
  LicenceScope.bundle => kPriceBundleMmk,
  _ => kPricePerTrackMmk,
};

/// Whether [scope] unlocks Pro content for [track]
/// ('korea' | 'japan' | 'english' | 'china').
bool scopeUnlocks(LicenceScope scope, String track) =>
    scope == LicenceScope.bundle || scope.name == track;

/// Tracks unlocked by [scope], in display order.
List<String> unlockedTracks(LicenceScope scope) => [
  for (final track in kLicenceTracks)
    if (scopeUnlocks(scope, track)) track,
];

/// A verified entitlement: what a valid key grants on this device.
class LicenceEntitlement {
  const LicenceEntitlement({required this.scope, required this.serial});
  final LicenceScope scope;
  final String serial;
  bool unlocks(String track) => scopeUnlocks(scope, track);
  List<String> get tracks => unlockedTracks(scope);
  int get priceMmk => priceMmkForScope(scope);
}

/// Message a buyer can paste to Smith on Telegram to buy [scope].
String licenceBuyMessage(LicenceScope scope, String deviceCode) {
  final what = scope == LicenceScope.bundle
      ? 'ALL bundle (Korea+Japan+English+China)'
      : scope.name.toUpperCase();
  return 'Mm Lang Exam Pro ဝယ်ချင်ပါတယ် — $what '
      '(${priceMmkForScope(scope)} MMK)\nDevice code: $deviceCode';
}

// --- Device code -----------------------------------------------------------

/// Normalizes a Device code for hashing: uppercase, alphanumerics only,
/// so dashes/spaces/case typed by the buyer do not matter.
String normalizeDeviceCode(String code) =>
    code.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

/// Formats raw device bytes as a copyable Device code, e.g.
/// `K7XF-H5CO-KCUW-UIQP` (10 bytes -> 16 base32 chars, grouped by 4).
String formatDeviceCode(List<int> bytes) {
  final encoded = base32Encode(bytes);
  return [
    for (var i = 0; i < encoded.length; i += 4)
      encoded.substring(i, i + 4 > encoded.length ? encoded.length : i + 4),
  ].join('-');
}

/// A fresh random Device code (10 secure-random bytes). Generate once,
/// persist it, and reuse it forever — see [DeviceCodeStore].
String generateDeviceCode({Random? random}) {
  final r = random ?? Random.secure();
  return formatDeviceCode(List<int>.generate(10, (_) => r.nextInt(256)));
}

bool isValidDeviceCode(String code) {
  final clean = normalizeDeviceCode(code);
  return clean.length >= 12 &&
      clean.length <= 32 &&
      base32Decode(clean) != null;
}

/// Persistence interface for the Device code. The user app implements this
/// over its existing local JSON state (a persisted `deviceCode` field);
/// the code must survive restarts and only change on reinstall/data-clear.
abstract interface class DeviceCodeStore {
  Future<String?> readDeviceCode();
  Future<void> writeDeviceCode(String code);
}

/// In-memory [DeviceCodeStore] for tests and previews.
class MemoryDeviceCodeStore implements DeviceCodeStore {
  MemoryDeviceCodeStore([this._code]);
  String? _code;
  @override
  Future<String?> readDeviceCode() async => _code;
  @override
  Future<void> writeDeviceCode(String code) async => _code = code;
}

/// Returns the persisted Device code, generating + persisting a new one
/// on first run (or if the stored value is missing/corrupt).
Future<String> loadOrCreateDeviceCode(
  DeviceCodeStore store, {
  Random? random,
}) async {
  final saved = await store.readDeviceCode();
  if (saved != null && isValidDeviceCode(saved)) {
    return formatDeviceCode(base32Decode(normalizeDeviceCode(saved))!);
  }
  final code = generateDeviceCode(random: random);
  await store.writeDeviceCode(code);
  return code;
}

/// First 16 bytes of SHA-512(device code), hex — bound into the signature.
String deviceCodeHash(String deviceCode) => hexEncode(
  sha512(utf8.encode(normalizeDeviceCode(deviceCode))).sublist(0, 16),
);

/// Short device tag embedded in the key text (first 8 base32 chars of
/// SHA-512(device code)) so a wrong-device key can be reported clearly.
String deviceTag(String deviceCode) => base32Encode(
  sha512(utf8.encode(normalizeDeviceCode(deviceCode))),
).substring(0, 8);

// --- Encoding helpers --------------------------------------------------------

String base32Encode(List<int> bytes) {
  final out = StringBuffer();
  var buffer = 0, bits = 0;
  for (final byte in bytes) {
    buffer = (buffer << 8) | byte;
    bits += 8;
    while (bits >= 5) {
      bits -= 5;
      out.write(_base32Alphabet[(buffer >> bits) & 31]);
    }
  }
  if (bits > 0) out.write(_base32Alphabet[(buffer << (5 - bits)) & 31]);
  return out.toString();
}

/// Returns null on any invalid character / impossible length.
List<int>? base32Decode(String text) {
  final out = <int>[];
  var buffer = 0, bits = 0;
  for (final unit in text.codeUnits) {
    final value = _base32Alphabet.indexOf(String.fromCharCode(unit));
    if (value < 0) return null;
    buffer = (buffer << 5) | value;
    bits += 5;
    if (bits >= 8) {
      bits -= 8;
      out.add((buffer >> bits) & 0xff);
    }
  }
  return out;
}

List<int> hexDecode(String hex) => [
  for (var i = 0; i + 1 < hex.length; i += 2)
    int.parse(hex.substring(i, i + 2), radix: 16),
];

String hexEncode(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

// --- Issue (admin only) + verify (user app) ----------------------------------

List<int> _licenceMessage(String tag, String serial, String deviceCode) =>
    utf8.encode('MMLANG|v1|$tag|$serial|${deviceCodeHash(deviceCode)}');

/// Builds a signed, device-bound licence key. [seed] is Smith's private
/// 32-byte seed — this runs in the admin app (and tests), never in the
/// user-app UI.
String buildLicenceKey(
  LicenceScope scope,
  String serial,
  List<int> seed, {
  required String deviceCode,
}) {
  final tag = licenceScopeTag(scope);
  final cleanSerial = serial.trim().toUpperCase();
  final signature = ed25519Sign(
    seed,
    _licenceMessage(tag, cleanSerial, deviceCode),
  );
  final encoded = base32Encode(signature);
  final groups = <String>[
    for (var i = 0; i < encoded.length; i += 4)
      encoded.substring(i, i + 4 > encoded.length ? encoded.length : i + 4),
  ];
  return 'MMLANG-$tag-$cleanSerial-${deviceTag(deviceCode)}-${groups.join('-')}';
}

enum LicenceVerdict { valid, invalid, wrongDevice }

class LicenceCheck {
  const LicenceCheck(this.scope, this.verdict, [this.serial = '']);
  final LicenceScope scope;
  final LicenceVerdict verdict;
  final String serial;
  bool get ok => verdict == LicenceVerdict.valid;

  /// The granted entitlement, or null unless [ok].
  LicenceEntitlement? get entitlement =>
      ok ? LicenceEntitlement(scope: scope, serial: serial) : null;
}

/// Verify against an explicit public key (tests / key rotation) for the
/// device identified by [deviceCode].
LicenceCheck checkLicenceKeyWith(
  String key,
  List<int> publicKey, {
  required String deviceCode,
}) {
  const invalid = LicenceCheck(LicenceScope.none, LicenceVerdict.invalid);
  final cleaned = key.trim().toUpperCase().replaceAll(RegExp(r'\s+'), '');
  final parts = cleaned.split('-');
  if (parts.length < 5 || parts[0] != 'MMLANG') return invalid;
  final scope = licenceScopeFromTag(parts[1]);
  if (scope == LicenceScope.none) return invalid;
  final serial = parts[2];
  if (!RegExp(r'^[A-Z0-9]{4,16}$').hasMatch(serial)) return invalid;
  final tag = parts[3];
  if (tag.length != 8) return invalid;
  if (tag != deviceTag(deviceCode)) {
    return const LicenceCheck(LicenceScope.none, LicenceVerdict.wrongDevice);
  }
  final signature = base32Decode(parts.sublist(4).join());
  if (signature == null || signature.length != 64) return invalid;
  final ok = ed25519Verify(
    publicKey,
    _licenceMessage(parts[1], serial, deviceCode),
    signature,
  );
  return ok ? LicenceCheck(scope, LicenceVerdict.valid, serial) : invalid;
}

/// Verify against the embedded Mm Lang Exam public key for this device.
LicenceCheck checkLicenceKey(String key, {required String deviceCode}) =>
    checkLicenceKeyWith(
      key,
      hexDecode(licencePublicKeyHex),
      deviceCode: deviceCode,
    );

/// Convenience scope-only verify (none unless valid for this device).
/// NOTE: unlike the old placeholder `verifyLicenceKey(key)` in logic.dart,
/// this requires the device code — a key only verifies on its own device.
LicenceScope verifyLicenceKey(String key, {required String deviceCode}) =>
    checkLicenceKey(key, deviceCode: deviceCode).scope;
