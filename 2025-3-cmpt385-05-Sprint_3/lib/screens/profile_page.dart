import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:eatCanada/widgets/client_card_widget.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  bool _loading = true;
  String? _error;

  Map<String, dynamic>? _clientData;
  int? _clientId;

  final _auth = FirebaseAuth.instance;
  final _firestore = FirebaseFirestore.instance;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<Map<String, dynamic>?> _getClientData(int clientNumber) async {
    final doc = await _firestore
        .collection('clients')
        .doc(clientNumber.toString())
        .get();

    if (!doc.exists) return null;

    final data = doc.data()!;
    data['clientNumber'] = clientNumber;

    // Get QR
    final qr = await _firestore
        .collection('qrcodes')
        .where('CLIENT_NUMBER', isEqualTo: clientNumber)
        .limit(1)
        .get();

    data['qrId'] = qr.docs.isNotEmpty ? qr.docs.first.id : null;

    // Fetch site name from schedules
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

    return data;
  }

  Future<void> _loadProfile() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;

      final doc = await _firestore.collection('users').doc(user.uid).get();
      if (!doc.exists) return;

      final data = doc.data()!;
      final role = data['role'];
      final clientId = data['CLIENT_NUMBER'];

      Map<String, dynamic>? clientData;

      if (role == 'client' && clientId != null) {
        clientData = await _getClientData(clientId);
      }

      setState(() {
        _clientId = clientId;
        _clientData = clientData;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = "Failed to load profile.";
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return Center(child: Text(_error!));

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Only show the client card
            if (_clientData != null) ClientCardWidget(data: _clientData!),
            const SizedBox(height: 20),

            // Logout button
            ElevatedButton.icon(
              onPressed: () async {
                await _auth.signOut();
                if (!mounted) return;
                Navigator.pushNamedAndRemoveUntil(context, '/', (_) => false);
              },
              icon: const Icon(Icons.logout),
              label: const Text("Log Out"),
            ),
          ],
        ),
      ),
    );
  }
}
