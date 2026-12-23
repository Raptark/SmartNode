import 'dart:typed_data';

import 'package:usb_serial/usb_serial.dart';

import 'esp_flasher.dart';

/// كابل OTG حقيقي (CH340 و CP210x و FTDI و CDC)
class UsbLink implements SerialLink {
  final UsbPort port;
  UsbLink(this.port);

  @override
  Stream<Uint8List> get input => port.inputStream!;
  @override
  Future<void> write(Uint8List data) => port.write(data);
  @override
  Future<void> setBaud(int baud) => port.setPortParameters(baud, UsbPort.DATABITS_8, UsbPort.STOPBITS_1, UsbPort.PARITY_NONE);
  @override
  Future<void> setDTR(bool v) => port.setDTR(v);
  @override
  Future<void> setRTS(bool v) => port.setRTS(v);
}
