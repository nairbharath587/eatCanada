import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:eatCanada/widgets/client_card_widget.dart';
import 'package:eatCanada/services/site_service.dart';

class CheckUserWidget extends StatefulWidget {
  const CheckUserWidget({super.key});

  @override
  State<CheckUserWidget> createState() => _CheckUserWidgetState();
}

class _CheckUserWidgetState extends State<CheckUserWidget> {
  final TextEditingController _userIdController = TextEditingController();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  bool _loading = false;
  Map<String, dynamic>? _clientData;
  String? _error;

  @override
  void dispose() {
    _userIdController.dispose();
    super.dispose();
  }

  // Fetch client data by CLIENT_NUMBER
  Future<void> _searchClientByNumber(int clientNumber) async {
    setState(() {
      _loading = true;
      _error = null;
      _clientData = null;
    });

    try {
      // Fetch client document
      final clientQuery = await _firestore
          .collection('clients')
          .where('CLIENT_NUMBER', isEqualTo: clientNumber)
          .limit(1)
          .get();

      if (clientQuery.docs.isEmpty) {
        setState(() => _error = 'No client found with number $clientNumber');
        return;
      }

      final clientDoc = clientQuery.docs.first;
      final data = Map<String, dynamic>.from(clientDoc.data());
      data['clientNumber'] = clientNumber;

      // Fetch QR doc for this client
      final qrQuery = await _firestore
          .collection('qrcodes')
          .where('CLIENT_NUMBER', isEqualTo: clientNumber)
          .limit(1)
          .get();

      data['qrId'] = qrQuery.docs.isNotEmpty ? qrQuery.docs.first.id : null;

      // Map FOOD_DISTRIBUTION_SITE to SITE name
      final siteId = data['FOOD_DISTRIBUTION_SITE'];
      if (siteId != null) {
        final siteDoc = await _firestore
            .collection('schedules')
            .doc(siteId.toString())
            .get();
        data['SITE'] = siteDoc.exists ? siteDoc['SITE'] : 'Unknown Site';
      } else {
        data['SITE'] = 'Unknown Site';
      }

      setState(() => _clientData = data);
    } catch (e) {
      setState(() => _error = 'Error fetching client: $e');
    } finally {
      setState(() => _loading = false);
    }
  }

  // Handle QR scan
  Future<void> _handleQrScan(String qrDocId) async {
    setState(() {
      _loading = true;
      _error = null;
      _clientData = null;
    });

    try {
      final qrDoc = await _firestore.collection('qrcodes').doc(qrDocId).get();

      if (!qrDoc.exists) {
        setState(() => _error = 'Invalid QR Code');
        return;
      }

      final clientNumber = qrDoc['CLIENT_NUMBER'];
      if (clientNumber == null) {
        setState(() => _error = 'QR code missing client number');
        return;
      }

      _userIdController.text = clientNumber.toString();
      await _searchClientByNumber(clientNumber);
    } catch (e) {
      setState(() => _error = 'Error scanning QR: $e');
    } finally {
      setState(() => _loading = false);
    }
  }

  // Check-in client
  Future<void> _checkInClient() async {
    if (_clientData == null) return;

    final clientNumber = _clientData!['clientNumber'];
    if (clientNumber == null) return;

    // 1️⃣ Check client status
    final status = (_clientData!['STATUS'] ?? '')
        .toString()
        .trim()
        .toLowerCase();
    if (status != 'active') {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Client is inactive.")));
      return;
    }

    // 2️⃣ Check site
    final siteService = SiteService();
    final currentSiteId = (await siteService.getSelectedSiteId()).toString();
    final clientSiteId = _clientData!['FOOD_DISTRIBUTION_SITE'].toString();

    if (clientSiteId != currentSiteId) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Client is at the wrong site.")),
      );
      return;
    }

    // 3️⃣ Prevent multiple check-ins today
    final today = DateTime.now();
    final startOfDay = DateTime(today.year, today.month, today.day);

    final existing = await _firestore
        .collection('scan_logs')
        .where('clientNumber', isEqualTo: clientNumber.toString())
        .where('scannedAt', isGreaterThanOrEqualTo: startOfDay)
        .get();

    if (existing.docs.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Already checked in today.")),
      );
      return;
    }

    // 4️⃣ Log check-in
    await _firestore.collection('scan_logs').add({
      'clientNumber': clientNumber.toString(),
      'siteId': currentSiteId,
      'scannedAt': FieldValue.serverTimestamp(),
      'success': true,
    });

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text("Check-in successful!")));
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          const SizedBox(height: 20),

          // QR Scanner Button
          SizedBox(
            width: 150,
            height: 150,
            child: ElevatedButton(
              onPressed: () {
                Navigator.push<void>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => QRScannerPage(onScanned: _handleQrScan),
                  ),
                );
              },
              child: const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.qr_code_scanner, size: 50),
                  SizedBox(height: 10),
                  Text('Scan QR Code'),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // Search by client number
          const Text(
            'Or Search by Client Number',
            style: TextStyle(fontSize: 18),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _userIdController,
            decoration: const InputDecoration(labelText: 'Client Number'),
            keyboardType: TextInputType.number,
            onFieldSubmitted: (_) {
              final clientNumber = int.tryParse(_userIdController.text);
              if (clientNumber != null) _searchClientByNumber(clientNumber);
            },
          ),
          const SizedBox(height: 12),
          _loading
              ? const CircularProgressIndicator()
              : ElevatedButton.icon(
                  onPressed: () {
                    final clientNumber = int.tryParse(_userIdController.text);
                    if (clientNumber != null)
                      _searchClientByNumber(clientNumber);
                  },
                  icon: const Icon(Icons.search),
                  label: const Text('Search'),
                ),
          const SizedBox(height: 12),
          if (_error != null)
            Text(_error!, style: const TextStyle(color: Colors.red)),

          // Display client card
          if (_clientData != null) ...[
            const SizedBox(height: 20),
            ClientCardWidget(data: _clientData!),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _checkInClient,
              child: const Text("Check In Client"),
            ),
          ],
        ],
      ),
    );
  }
}

/// QR Scanner Page
class QRScannerPage extends StatefulWidget {
  const QRScannerPage({super.key, required this.onScanned});
  final void Function(String) onScanned;

  @override
  State<QRScannerPage> createState() => _QRScannerPageState();
}

class _QRScannerPageState extends State<QRScannerPage> {
  final MobileScannerController _controller = MobileScannerController();
  bool _scanned = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleScan(String rawValue) {
    if (_scanned) return;
    _scanned = true;

    widget.onScanned(rawValue);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan Client QR Code')),
      body: MobileScanner(
        controller: _controller,
        onDetect: (capture) {
          final barcodes = capture.barcodes;
          if (barcodes.isEmpty) return;
          final raw = barcodes.first.rawValue ?? '';
          if (raw.isEmpty) return;
          _handleScan(raw);
        },
      ),
    );
  }
}
