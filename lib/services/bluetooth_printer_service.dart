import 'dart:io';

import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

class BluetoothPrinterService extends ChangeNotifier {
  bool _connected = false;
  bool _busy = false;
  String? _connectedMac;
  String? _connectedName;
  List<BluetoothInfo> _pairedDevices = const [];
  String? _lastError;

  bool get isConnected => _connected;
  bool get isBusy => _busy;
  String? get connectedMac => _connectedMac;
  String? get connectedName => _connectedName;
  List<BluetoothInfo> get pairedDevices => _pairedDevices;
  String? get lastError => _lastError;

  Future<bool> ensureBluetoothPermissions() async {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) return true;

    if (Platform.isAndroid) {
      final statuses = await [
        Permission.bluetoothConnect,
        Permission.bluetoothScan,
      ].request();

      final connectGranted =
          statuses[Permission.bluetoothConnect]?.isGranted ?? false;
      final scanGranted =
          statuses[Permission.bluetoothScan]?.isGranted ?? false;
      if (connectGranted && scanGranted) return true;
    }

    return PrintBluetoothThermal.isPermissionBluetoothGranted;
  }

  Future<void> refreshStatus({String? savedMac, String? savedName}) async {
    try {
      _connected = await PrintBluetoothThermal.connectionStatus;
      if (_connected && _connectedMac == null && savedMac != null) {
        _connectedMac = savedMac;
        _connectedName = savedName;
      }
      if (!_connected) {
        _connectedMac = null;
        _connectedName = null;
      }
    } catch (_) {
      _connected = false;
    }
    notifyListeners();
  }

  Future<List<BluetoothInfo>> loadPairedDevices() async {
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      final granted = await ensureBluetoothPermissions();
      if (!granted) {
        throw StateError('Izin Bluetooth belum diberikan.');
      }
      final enabled = await PrintBluetoothThermal.bluetoothEnabled;
      if (!enabled) {
        throw StateError('Bluetooth HP belum dinyalakan.');
      }
      _pairedDevices = await PrintBluetoothThermal.pairedBluetooths;
      return _pairedDevices;
    } catch (e) {
      _lastError = e.toString();
      rethrow;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> connect({required String mac, String? name}) async {
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      final granted = await ensureBluetoothPermissions();
      if (!granted) {
        throw StateError('Izin Bluetooth belum diberikan.');
      }
      final enabled = await PrintBluetoothThermal.bluetoothEnabled;
      if (!enabled) {
        throw StateError('Nyalakan Bluetooth terlebih dahulu.');
      }
      final ok = await PrintBluetoothThermal.connect(macPrinterAddress: mac);
      _connected = ok;
      if (ok) {
        _connectedMac = mac;
        _connectedName = name ?? mac;
      } else {
        _lastError = 'Gagal terhubung ke printer.';
      }
      return ok;
    } catch (e) {
      _connected = false;
      _lastError = e.toString();
      rethrow;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> disconnect() async {
    try {
      await PrintBluetoothThermal.disconnect;
    } finally {
      _connected = false;
      _connectedMac = null;
      _connectedName = null;
      notifyListeners();
    }
  }

  Future<bool> printRawReceiptText(
    String receiptText, {
    String? fallbackMac,
    String? fallbackName,
    String printerFontSize = 'tall_bold',
  }) async {
    _busy = true;
    _lastError = null;
    notifyListeners();
    try {
      var connected = await PrintBluetoothThermal.connectionStatus;
      if (!connected && fallbackMac != null && fallbackMac.isNotEmpty) {
        connected = await PrintBluetoothThermal.connect(
          macPrinterAddress: fallbackMac,
        );
        if (connected) {
          _connected = true;
          _connectedMac = fallbackMac;
          _connectedName = fallbackName ?? fallbackMac;
        }
      }
      if (!connected) {
        throw StateError('Printer Bluetooth belum terhubung.');
      }

      final profile = await CapabilityProfile.load();
      final generator = Generator(PaperSize.mm58, profile);
      final bytes = <int>[];
      bytes.addAll(generator.reset());

      final bodyStyle = switch (printerFontSize) {
        'large_bold' => const PosStyles(
            align: PosAlign.left,
            bold: true,
            width: PosTextSize.size2,
            height: PosTextSize.size2,
          ),
        'normal_bold' => const PosStyles(
            align: PosAlign.left,
            bold: true,
            width: PosTextSize.size1,
            height: PosTextSize.size1,
          ),
        _ => const PosStyles(
            align: PosAlign.left,
            bold: true,
            width: PosTextSize.size1,
            height: PosTextSize.size2,
          ),
      };

      const highlightStyle = PosStyles(
        align: PosAlign.left,
        bold: true,
        width: PosTextSize.size1,
        height: PosTextSize.size2,
      );

      final lines = receiptText.split('\n');
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        final isHeaderOrTotal = i == 0 || line.startsWith('Total:');
        bytes.addAll(
          generator.text(
            line,
            styles: isHeaderOrTotal && printerFontSize != 'large_bold'
                ? highlightStyle
                : bodyStyle,
          ),
        );
      }
      bytes.addAll(generator.feed(3));

      final result = await PrintBluetoothThermal.writeBytes(bytes);
      if (!result) {
        throw StateError('Printer gagal menerima data cetak.');
      }
      return true;
    } catch (e) {
      _lastError = e.toString();
      rethrow;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }
}
