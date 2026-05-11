import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../widgets/modern_app_bar.dart';
import '../widgets/site_selector.dart';
import 'scanned_client_page.dart';

class ClientQRScannerPage extends StatefulWidget {
  const ClientQRScannerPage({super.key});

  @override
  _ClientQRScannerPageState createState() => _ClientQRScannerPageState();
}

class _ClientQRScannerPageState extends State<ClientQRScannerPage> {
  final MobileScannerController _controller = MobileScannerController();
  bool _scanned = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> logScan(String qrId, bool success) async {
    final qrDoc = await FirebaseFirestore.instance
        .collection('qrcodes')
        .doc(qrId)
        .get();

    final CLIENT_NUMBER = qrDoc.exists ? qrDoc['CLIENT_NUMBER'] : null;

    await FirebaseFirestore.instance.collection('scan_logs').add({
      'qrId': qrId,
      'CLIENT_NUMBER': CLIENT_NUMBER,
      'scannedAt': FieldValue.serverTimestamp(),
      'success': success,
    });
  }

  Future<bool> checkClientExists(String qrId) async {
    final qrDoc = await FirebaseFirestore.instance
        .collection('qrcodes')
        .doc(qrId)
        .get();

    if (!qrDoc.exists) return false;

    final CLIENT_NUMBER = qrDoc['CLIENT_NUMBER'];

    final clientDoc = await FirebaseFirestore.instance
        .collection('clients')
        .doc(CLIENT_NUMBER)
        .get();

    return clientDoc.exists;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: ModernAppBar(
        title: 'Scan Client QR Code',
        actions: const [SiteSelector()],
      ),
      body: MobileScanner(
        controller: _controller,
        onDetect: (barcodeCapture) async {
          if (_scanned) return;
          final barcode = barcodeCapture.barcodes.first;
          final scannedQrId = barcode.rawValue ?? '';
          _scanned = true;

          await _controller.stop();

          final clientExists = await checkClientExists(scannedQrId);
          await logScan(scannedQrId, clientExists);

          if (!mounted) return;

          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) =>
                  ScannedClientPage(qrId: scannedQrId, success: clientExists),
            ),
          ).then((_) async {
            _scanned = false;
            await _controller.start();
          });
        },
      ),
    );
  }
}
