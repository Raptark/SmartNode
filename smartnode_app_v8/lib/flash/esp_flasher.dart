import 'dart:async';
import 'dart:convert' show utf8;
import 'dart:io' show ZLibEncoder;
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show md5;

/// حرق ESP8266 و ESP32 من الموبايل بكابل OTG
/// نفس بروتوكول esptool مع الـ ROM bootloader اللي جوه الشريحة (من غير stub)
class FlashError implements Exception {
  final String msg;
  FlashError(this.msg);
  @override
  String toString() => msg;
}

enum EspChip { esp8266, esp32 }

/// الكابل: USB في الأبلكيشن، أو بوردة وهمية في الاختبارات
abstract class SerialLink {
  Stream<Uint8List> get input;
  Future<void> write(Uint8List data);
  Future<void> setBaud(int baud);
  Future<void> setDTR(bool v);
  Future<void> setRTS(bool v);
}

class EspFlasher {
  final SerialLink port;
  final void Function(String) log;
  EspFlasher(this.port, this.log);

  static const _flashWriteSize = 0x400;
  static const _romBaud = 115200;
  static const _fastBaud = 460800;

  // أوامر الـ ROM
  static const _opFlashBegin = 0x02, _opFlashData = 0x03, _opFlashEnd = 0x04, _opSync = 0x08, _opReadReg = 0x0A;
  static const _opSpiSetParams = 0x0B, _opSpiAttach = 0x0D, _opChangeBaud = 0x0F;
  static const _opDeflBegin = 0x10, _opDeflData = 0x11, _opDeflEnd = 0x12, _opMd5 = 0x13;

  EspChip? chip;
  StreamSubscription<Uint8List>? _sub;
  final List<Uint8List> _packets = [];
  Completer<void>? _wake;
  final List<int> _cur = [];
  bool _inPkt = false, _esc = false;
  /// النصوص اللي البوردة بتطبعها بعد التشغيل (لـ SNCFG)
  final StringBuffer text = StringBuffer();

  Future<void> start() async {
    await port.setBaud(_romBaud);
    _sub = port.input.listen(_onData);
  }

  Future<void> close() async {
    await _sub?.cancel();
    _sub = null;
  }

  void _onData(Uint8List d) {
    if (text.length > 20000) text.clear();
    for (final b in d) {
      if (b >= 0x20 && b < 0x7f || b == 10) text.writeCharCode(b);
      if (b == 0xC0) {
        if (_inPkt && _cur.isNotEmpty) {
          _packets.add(Uint8List.fromList(_cur));
          _wake?.complete();
          _wake = null;
        }
        _cur.clear();
        _inPkt = true;
        _esc = false;
        continue;
      }
      if (!_inPkt) continue;
      if (_esc) {
        _cur.add(b == 0xDC ? 0xC0 : (b == 0xDD ? 0xDB : b));
        _esc = false;
      } else if (b == 0xDB) {
        _esc = true;
      } else {
        _cur.add(b);
      }
    }
  }

  Future<Uint8List?> _readPacket(Duration timeout) async {
    final end = DateTime.now().add(timeout);
    while (_packets.isEmpty) {
      final left = end.difference(DateTime.now());
      if (left.isNegative) return null;
      _wake = Completer<void>();
      try {
        await _wake!.future.timeout(left);
      } on TimeoutException {
        return null;
      }
    }
    return _packets.removeAt(0);
  }

  void _flushInput() {
    _packets.clear();
    _cur.clear();
    _inPkt = false;
  }

  Future<void> _write(List<int> raw) async {
    final out = <int>[0xC0];
    for (final b in raw) {
      if (b == 0xC0) {
        out.addAll(const [0xDB, 0xDC]);
      } else if (b == 0xDB) {
        out.addAll(const [0xDB, 0xDD]);
      } else {
        out.add(b);
      }
    }
    out.add(0xC0);
    await port.write(Uint8List.fromList(out));
  }

  static List<int> _u32(int v) => [v & 0xff, (v >> 8) & 0xff, (v >> 16) & 0xff, (v >> 24) & 0xff];
  static int _readU32(Uint8List b, int o) => b[o] | (b[o + 1] << 8) | (b[o + 2] << 16) | (b[o + 3] << 24);

  /// يبعت أمر ويستنى الرد بتاعه. بيرجع (value, data)
  Future<(int, Uint8List)> _cmd(int op, List<int> data, {int chk = 0, Duration timeout = const Duration(seconds: 3)}) async {
    final pkt = <int>[0x00, op, data.length & 0xff, (data.length >> 8) & 0xff, ..._u32(chk), ...data];
    await _write(pkt);
    final end = DateTime.now().add(timeout);
    while (true) {
      final left = end.difference(DateTime.now());
      if (left.isNegative) throw FlashError('البوردة مردتش (أمر 0x${op.toRadixString(16)})');
      final r = await _readPacket(left);
      if (r == null) throw FlashError('البوردة مردتش (أمر 0x${op.toRadixString(16)})');
      if (r.length < 8 || r[0] != 0x01 || r[1] != op) continue;
      final value = _readU32(r, 4);
      final body = Uint8List.sublistView(r, 8);
      final sl = chip == EspChip.esp32 ? 4 : (chip == EspChip.esp8266 ? 2 : (body.length >= 4 ? 4 : 2));
      if (body.length >= sl && body[body.length - sl] != 0) {
        throw FlashError('البوردة رفضت الأمر 0x${op.toRadixString(16)} (خطأ ${body[body.length - sl + 1]})');
      }
      return (value, body);
    }
  }

  static int _checksum(List<int> data) {
    var c = 0xEF;
    for (final b in data) {
      c ^= b;
    }
    return c;
  }

  // ------------------------------------------------------------------ الدخول على وضع الحرق
  Future<void> _resetToBootloader() async {
    await port.setDTR(false); // IO0 = HIGH
    await port.setRTS(true); //  EN = LOW (reset)
    await Future.delayed(const Duration(milliseconds: 100));
    await port.setDTR(true); //  IO0 = LOW
    await port.setRTS(false); // EN = HIGH
    await Future.delayed(const Duration(milliseconds: 60));
    await port.setDTR(false);
  }

  /// تشغيل عادي بعد الحرق
  Future<void> hardReset() async {
    await port.setDTR(false);
    await port.setRTS(true);
    await Future.delayed(const Duration(milliseconds: 120));
    await port.setRTS(false);
  }

  Future<void> connect() async {
    for (var attempt = 0; attempt < 8; attempt++) {
      if (attempt % 2 == 0) {
        log(attempt == 0 ? 'بندخّل البوردة وضع الحرق...' : 'محاولة تانية ($attempt)...');
        await _resetToBootloader();
      }
      _flushInput();
      try {
        await _cmd(_opSync, [0x07, 0x07, 0x12, 0x20, ...List.filled(32, 0x55)], timeout: const Duration(milliseconds: 250));
        // الـ ROM بيرد على SYNC كذا مرة، نتجاهل الباقي
        await Future.delayed(const Duration(milliseconds: 120));
        _flushInput();
        final magic = (await _cmd(_opReadReg, _u32(0x40001000))).$1;
        chip = switch (magic) {
          0xfff0c101 => EspChip.esp8266,
          0x00f01d83 => EspChip.esp32,
          _ => throw FlashError('الشريحة دي (0x${magic.toRadixString(16)}) مش مدعومة لسه. المدعوم: ESP8266 و ESP32 العادية.'),
        };
        log('اتصلنا بالبوردة: ${chip == EspChip.esp32 ? 'ESP32' : 'ESP8266'}');
        return;
      } on FlashError catch (e) {
        if (e.msg.contains('مش مدعومة')) rethrow;
      }
    }
    throw FlashError('مقدرناش نوصل للبوردة. دوس على زرار BOOT (أو FLASH) في البوردة وانت بتضغط "احرق"، واتأكد إن الكابل بتاع داتا مش شحن بس.');
  }

  // ------------------------------------------------------------------ الحرق
  /// ESP8266 ROM فيه غلطة في حساب المساحة اللي بتتمسح، esptool بيعوّضها كده
  static int _esp8266EraseSize(int offset, int size) {
    const sectorsPerBlock = 16, sectorSize = 0x1000;
    final numSectors = (size + sectorSize - 1) ~/ sectorSize;
    final startSector = offset ~/ sectorSize;
    var head = sectorsPerBlock - (startSector % sectorsPerBlock);
    if (numSectors < head) head = numSectors;
    if (numSectors < 2 * head) return (numSectors + 1) ~/ 2 * sectorSize;
    return (numSectors - head) * sectorSize;
  }

  Future<void> flash(Uint8List image, {int offset = 0, required void Function(double) progress}) async {
    if (chip == EspChip.esp32) {
      await _cmd(_opSpiAttach, List.filled(8, 0));
      await _cmd(_opSpiSetParams, [..._u32(0), ..._u32(4 * 1024 * 1024), ..._u32(0x10000), ..._u32(0x1000), ..._u32(0x100), ..._u32(0xFFFF)]);
      await _fastBaudTry();
      await _flashCompressed(image, offset, progress);
      await _verifyMd5(image, offset);
    } else {
      await _flashPlain(image, offset, progress);
    }
    log('خلص الحرق ✔');
  }

  Future<void> _fastBaudTry() async {
    try {
      await _cmd(_opChangeBaud, [..._u32(_fastBaud), ..._u32(0)]);
      await port.setBaud(_fastBaud);
      await Future.delayed(const Duration(milliseconds: 60));
      _flushInput();
      log('السرعة: $_fastBaud');
    } catch (_) {
      log('هنحرق بالسرعة العادية');
    }
  }

  Future<void> _flashPlain(Uint8List image, int offset, void Function(double) progress) async {
    final blocks = (image.length + _flashWriteSize - 1) ~/ _flashWriteSize;
    final erase = _esp8266EraseSize(offset, image.length);
    log('بنمسح مكان السوفت (${(image.length / 1024).round()} KB)...');
    await _cmd(_opFlashBegin, [..._u32(erase), ..._u32(blocks), ..._u32(_flashWriteSize), ..._u32(offset)],
        timeout: Duration(seconds: 10 + image.length ~/ 40000));
    for (var seq = 0; seq < blocks; seq++) {
      final start = seq * _flashWriteSize;
      final chunk = Uint8List(_flashWriteSize)..fillRange(0, _flashWriteSize, 0xFF);
      final end = (start + _flashWriteSize).clamp(0, image.length);
      chunk.setRange(0, end - start, image, start);
      await _cmdRetry(_opFlashData, [..._u32(chunk.length), ..._u32(seq), ..._u32(0), ..._u32(0), ...chunk], _checksum(chunk));
      progress((seq + 1) / blocks);
    }
    try {
      await _cmd(_opFlashEnd, _u32(1));
    } catch (_) {}
  }

  Future<void> _flashCompressed(Uint8List image, int offset, void Function(double) progress) async {
    final comp = Uint8List.fromList(ZLibEncoder(level: 9).convert(image));
    final blocks = (comp.length + _flashWriteSize - 1) ~/ _flashWriteSize;
    final eraseBlocks = (image.length + _flashWriteSize - 1) ~/ _flashWriteSize;
    final writeSize = eraseBlocks * _flashWriteSize;
    log('بنمسح مكان السوفت (${(image.length / 1024).round()} KB، مضغوط ${(comp.length / 1024).round()} KB)...');
    await _cmd(_opDeflBegin, [..._u32(writeSize), ..._u32(blocks), ..._u32(_flashWriteSize), ..._u32(offset)],
        timeout: Duration(seconds: 10 + writeSize ~/ 35000));
    for (var seq = 0; seq < blocks; seq++) {
      final start = seq * _flashWriteSize;
      final chunk = Uint8List.sublistView(comp, start, (start + _flashWriteSize).clamp(0, comp.length));
      await _cmdRetry(_opDeflData, [..._u32(chunk.length), ..._u32(seq), ..._u32(0), ..._u32(0), ...chunk], _checksum(chunk),
          timeout: const Duration(seconds: 8));
      progress((seq + 1) / blocks);
    }
    try {
      await _cmd(_opDeflEnd, _u32(1));
    } catch (_) {}
  }

  Future<void> _cmdRetry(int op, List<int> data, int chk, {Duration timeout = const Duration(seconds: 4)}) async {
    for (var i = 0;; i++) {
      try {
        await _cmd(op, data, chk: chk, timeout: timeout);
        return;
      } on FlashError {
        if (i >= 2) rethrow;
        _flushInput();
      }
    }
  }

  Future<void> _verifyMd5(Uint8List image, int offset) async {
    try {
      log('بنتأكد إن السوفت اتكتب صح...');
      final r = await _cmd(_opMd5, [..._u32(offset), ..._u32(image.length), ..._u32(0), ..._u32(0)],
          timeout: Duration(seconds: 8 + image.length ~/ 100000));
      final got = String.fromCharCodes(r.$2.take(32)).toLowerCase();
      final want = md5.convert(image).toString();
      if (got.length == 32 && got != want) throw FlashError('السوفت اتكتب غلط (MD5). جرّب تاني بكابل أقصر.');
      log('اتأكدنا ✔');
    } on FlashError catch (e) {
      if (e.msg.contains('MD5')) rethrow;
      log('مقدرناش نتأكد، بس الحرق خلص');
    }
  }

  // ------------------------------------------------------------------ بعد الحرق: إعدادات SmartNode بالكابل
  /// يرجع البوردة للتشغيل العادي، ويبعتلها SNCFG:{json} ويستنى SNCFG:OK
  Future<String> sendConfig(String json) async {
    await port.setBaud(_romBaud);
    await hardReset();
    log('البوردة بتشتغل...');
    await Future.delayed(const Duration(seconds: 5));
    for (var i = 0; i < 3; i++) {
      text.clear();
      await port.write(Uint8List.fromList('\nSNINFO\n'.codeUnits));
      await Future.delayed(const Duration(milliseconds: 1500));
      if (text.toString().contains('SNINFO:')) break;
    }
    if (!text.toString().contains('SNINFO:')) {
      throw FlashError('البوردة مش بترد على الكابل. لو لسه محروقة، استنى ثواني وجرّب "ابعت الإعدادات بس".');
    }
    final info = RegExp(r'SNINFO:(\{[^\n]*\})').firstMatch(text.toString())?.group(1) ?? '';
    log('البوردة شغالة $info');
    text.clear();
    await port.write(Uint8List.fromList(utf8.encode('SNCFG:$json\n')));
    for (var i = 0; i < 24; i++) {
      await Future.delayed(const Duration(milliseconds: 500));
      final t = text.toString();
      if (t.contains('SNCFG:OK')) {
        log('الإعدادات اتحفظت ✔ البوردة بتعيد التشغيل وبتتصل بالواي فاي');
        return info;
      }
      final e = RegExp(r'SNCFG:ERR([^\n]*)').firstMatch(t);
      if (e != null) throw FlashError('البوردة رفضت الإعدادات:${e.group(1)}');
    }
    throw FlashError('البوردة مأكدتش إنها حفظت الإعدادات.');
  }
}
