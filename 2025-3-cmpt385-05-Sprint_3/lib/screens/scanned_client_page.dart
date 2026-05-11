import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class ScannedClientPage extends StatelessWidget {
  final String qrId;
  final bool success;

  const ScannedClientPage({Key? key, required this.qrId, required this.success})
    : super(key: key);

  Future<Map<String, dynamic>?> getClientData(String qrId) async {
    final qrDoc = await FirebaseFirestore.instance
        .collection('qrcodes')
        .doc(qrId)
        .get();
    if (!qrDoc.exists) return null;

    final CLIENT_NUMBER = qrDoc['CLIENT_NUMBER'];

    final clientDoc = await FirebaseFirestore.instance
        .collection('clients')
        .doc(CLIENT_NUMBER)
        .get();

    return clientDoc.exists ? clientDoc.data() : null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Client Details')),
      body: FutureBuilder<Map<String, dynamic>?>(
        future: getClientData(qrId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(child: CircularProgressIndicator());
          } else if (!success) {
            return Center(child: Text('No client found'));
          } else if (!snapshot.hasData || snapshot.data == null) {
            return Center(child: Text('Client not found'));
          } else {
            final data = snapshot.data!;
            return Padding(
              padding: EdgeInsets.all(16.0),
              child: ListView(
                children: [
                  Text(
                    "First: ${data['FIRST']}",
                    style: TextStyle(fontSize: 18),
                  ),
                  SizedBox(height: 4),
                  Text("Last: ${data['LAST']}", style: TextStyle(fontSize: 18)),
                  SizedBox(height: 4),
                  Text(
                    "Email: ${data['EMAIL']}",
                    style: TextStyle(fontSize: 18),
                  ),
                  SizedBox(height: 4),
                  Text(
                    "Contact: ${data['CONTACT_NUMBER']}",
                    style: TextStyle(fontSize: 18),
                  ),
                  SizedBox(height: 4),
                  Text(
                    "Site: ${data['FOOD_DISTRIBUTION_SITE']}",
                    style: TextStyle(fontSize: 18),
                  ),
                  SizedBox(height: 4),
                  Text(
                    "Food Preference: ${data['FOOD_PREFERENCE']}",
                    style: TextStyle(fontSize: 18),
                  ),
                  SizedBox(height: 4),
                  Text(
                    "Low Income: ${data['IS_LOWINCOME']}",
                    style: TextStyle(fontSize: 18),
                  ),

                  Text(
                    'QR Scan Success: $success',
                    style: TextStyle(
                      fontSize: 18,
                      color: success ? Colors.green : Colors.red,
                    ),
                  ),
                ],
              ),
            );
          }
        },
      ),
    );
  }
}
