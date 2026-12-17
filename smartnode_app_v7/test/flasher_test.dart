// اختبار الحرق من الموبايل على بوردة وهمية بتتكلم زي الـ ROM bootloader بتاع ESP8266 و ESP32
// flutter test test/flasher_test.dart
import 'dart:async';
import 'dart:convert';
import 'dart:io' show ZLibDecoder;
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show md5;
import 'package:flutter_test/flutter_test.dart';
import 'package:smartnode_app/flash/esp_flasher.dart';

class FakeRom implements SerialLink {
  final bool esp32;
  FakeRom({required this.esp32});

  final _out = StreamController<Uint8List>.broadcast();
  final flash = Uint8List(4 * 1024 * 1024)..fillRange(0, 4 * 1024 * 1024, 0xFF);
  bool dtr = false, rts = false, boot = false;
  String? savedConfig;
  int baud = 0;
  final List<int> _frame = [];
  bool _in = false, _esc = false;
  final List<int> _line = [];
  // حالة الحرق
  int _offset = 0, _seq = 0;
  final List<int> _comp = [];
  bool _defl = false;

  @override
  Stream<Uint8List> get input => _out.stream;
  @override
  Future<void> setBaud(int b) async => baud = b;
  @override
  Future<void> setDTR(bool v) async => dtr = v;
  @override
  Future<void> setRTS(bool v) async {
    if (rts && !v) boot = dtr; // خرجت من الـ reset: IO0 واطي = وضع الحرق
    rts = v;
  }

  void _send(List<int> raw) {
    final o = <int>[0xC0];
    for (final b in raw) {
      if (b == 0xC0) {
        o.addAll([0xDB, 0xDC]);
      } else if (b == 0xDB) {
        o.addAll([0xDB, 0xDD]);
      } else {
        o.add(b);
      }
    }
    o.add(0xC0);
    // الرد بيتقسم على كذا حتة زي الـ USB الحقيقي
    scheduleMicrotask(() {
      for (var i = 0; i < o.length; i += 7) {
        _out.add(Uint8List.fromList(o.sublist(i, min(i + 7, o.length))));
      }
    });
  }

  void _reply(int op, {int value = 0, List<int> data = const [], int status = 0}) {
    final body = [...data, status, 0, if (esp32) ...[0, 0]];
    _send([0x01, op, body.length & 0xff, body.length >> 8, value & 0xff, (value >> 8) & 0xff, (value >> 16) & 0xff, (value >> 24) & 0xff, ...body]);
  }

  static int u32(List<int> b, int o) => b[o] | (b[o + 1] << 8) | (b[o + 2] << 16) | (b[o + 3] << 24);

  @override
  Future<void> write(Uint8List data) async {
    if (!boot) {
      for (final b in data) {
        if (b == 10) {
          final l = utf8.decode(_line);
          _line.clear();
          if (l == 'SNINFO') _out.add(Uint8List.fromList(utf8.encode('SNINFO:{"id":"abc123","chip":"${esp32 ? 'ESP32' : 'ESP8266'}","fw":"0.4.0"}\n')));
          if (l.startsWith('SNCFG:')) {
            jsonDecode(l.substring(6));
            savedConfig = l.substring(6);
            _out.add(Uint8List.fromList(utf8.encode('SNCFG:OK\n')));
          }
        } else {
          _line.add(b);
        }
      }
      return;
    }
    for (final b in data) {
      if (b == 0xC0) {
        if (_in && _frame.isNotEmpty) _handle(Uint8List.fromList(_frame));
        _frame.clear();
        _in = true;
        continue;
      }
      if (_esc) {
        _frame.add(b == 0xDC ? 0xC0 : 0xDB);
        _esc = false;
      } else if (b == 0xDB) {
        _esc = true;
      } else {
        _frame.add(b);
      }
    }
  }

  void _handle(Uint8List p) {
    final op = p[1], len = p[2] | (p[3] << 8), chk = u32(p, 4), d = p.sublist(8);
    expect(d.length, len, reason: 'طول الأمر');
    switch (op) {
      case 0x08:
        expect(d.sublist(0, 4), [0x07, 0x07, 0x12, 0x20]);
        for (var i = 0; i < 8; i++) {
          _reply(op);
        }
      case 0x0A:
        expect(u32(d, 0), 0x40001000);
        _reply(op, value: esp32 ? 0x00f01d83 : 0xfff0c101);
      case 0x0D || 0x0B || 0x0F:
        expect(esp32, true, reason: 'الأوامر دي لـ ESP32 بس');
        _reply(op);
      case 0x02 || 0x10:
        _offset = u32(d, 12);
        _seq = 0;
        _comp.clear();
        _defl = op == 0x10;
        if (_defl) expect(esp32, true);
        _reply(op);
      case 0x03 || 0x11:
        final size = u32(d, 0), seq = u32(d, 4), block = d.sublist(16);
        expect(seq, _seq, reason: 'ترتيب البلوكات');
        expect(block.length, size);
        var c = 0xEF;
        for (final x in block) {
          c ^= x;
        }
        expect(chk, c, reason: 'checksum');
        if (op == 0x03) {
          expect(block.length, 0x400, reason: 'ROM محتاج بلوك 1024 كامل');
          flash.setRange(_offset + seq * 0x400, _offset + seq * 0x400 + 0x400, block);
        } else {
          _comp.addAll(block);
        }
        _seq++;
        _reply(op);
      case 0x04 || 0x12:
        if (_defl) _inflate();
        _reply(op);
      case 0x13:
        if (_defl && _comp.isNotEmpty) _inflate();
        final o = u32(d, 0), n = u32(d, 4);
        _reply(op, data: ascii.encode(md5.convert(flash.sublist(o, o + n)).toString()));
      default:
        _reply(op, status: 1);
    }
  }

  void _inflate() {
    final raw = ZLibDecoder().convert(_comp);
    flash.setRange(_offset, _offset + raw.length, raw);
    _comp.clear();
  }
}

Uint8List fakeImage(int n) {
  final r = Random(7);
  // فيه 0xC0 و 0xDB كتير عشان نختبر الـ escape، وحتت 0xFF زي الملفات الحقيقية
  return Uint8List.fromList(List.generate(n, (i) => i % 5000 < 1500 ? 0xFF : (i % 97 == 0 ? 0xC0 : (i % 89 == 0 ? 0xDB : r.nextInt(256)))));
}

void main() {
  for (final esp32 in [false, true]) {
    test('حرق ${esp32 ? 'ESP32' : 'ESP8266'} وإرسال الإعدادات', () async {
      final rom = FakeRom(esp32: esp32);
      final logs = <String>[];
      final f = EspFlasher(rom, logs.add);
      await f.start();
      await f.connect();
      expect(f.chip, esp32 ? EspChip.esp32 : EspChip.esp8266);
      final img = fakeImage(150 * 1024 + 123);
      var last = 0.0;
      await f.flash(img, progress: (p) => last = p);
      expect(last, 1.0);
      expect(rom.flash.sublist(0, img.length), img, reason: 'اللي اتكتب لازم يطابق الملف');
      expect(rom.flash[img.length], 0xFF);
      if (esp32) expect(logs.any((l) => l.contains('اتأكدنا')), true);
      final cfg = jsonEncode({'name': 'بوابة', 'wifi': {'ssid': 'بيتي', 'pass': 'x'}});
      final info = await f.sendConfig(cfg);
      expect(info, contains('abc123'));
      expect(jsonDecode(rom.savedConfig!)['name'], 'بوابة');
      await f.close();
    }, timeout: const Timeout(Duration(seconds: 60)));
  }

  test('الشريحة الغلط بترفض بوضوح', () async {
    final rom = _OtherChip();
    final f = EspFlasher(rom, (_) {});
    await f.start();
    await expectLater(f.connect(), throwsA(isA<FlashError>()));
  });
}

class _OtherChip extends FakeRom {
  _OtherChip() : super(esp32: true);
  @override
  void _reply(int op, {int value = 0, List<int> data = const [], int status = 0}) =>
      super._reply(op, value: op == 0x0A ? 0x09 : value, data: data, status: status);
}
