import 'package:flutter/services.dart';

/// الجزء اللي جوه أندرويد: مفتاح الـNFC وربط الواي فاي.
class Native {
  static const _ch = MethodChannel('doorkey/native');

  static Future<T?> _call<T>(String m, [Map<String, dynamic>? a]) async {
    try {
      return await _ch.invokeMethod<T>(m, a);
    } catch (_) {
      return null;
    }
  }

  static Future<String> key() async => await _call<String>('getKey') ?? '';
  static Future<String> id() async => await _call<String>('getId') ?? '';
  static Future<bool> setKey(String k) async => await _call<bool>('setKey', {'key': k}) ?? false;
  static Future<void> newKey() async {
    await _call<bool>('newKey');
  }
  static Future<void> startPairing() async {
    await _call<bool>('startPairing');
  }
  static Future<void> stopPairing() async {
    await _call<bool>('stopPairing');
  }
  static Future<int> pairingLeft() async => await _call<int>('pairingLeft') ?? 0;

  /// "on" | "off" | "none"
  static Future<String> nfcState() async => await _call<String>('nfcState') ?? 'none';
  static Future<void> openNfcSettings() async {
    await _call<bool>('openNfcSettings');
  }
  static Future<void> bindWifi() async {
    await _call<bool>('bindWifi');
  }

  /// مفاتيح شاشة الموبايل
  static Future<void> setWidget(String json) async {
    await _call<bool>('setWidget', {'json': json});
  }

  static Future<bool> pinWidget() async => await _call<bool>('pinWidget') ?? false;

  static Future<void> unbindWifi() async {
    await _call<bool>('unbindWifi');
  }
}
