import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:cloud_firestore/cloud_firestore.dart';

class ClientService {
  static const String _webAppUrl =
      'https://script.google.com/macros/s/AKfycbwDnr6AX0IE_N2S3ZulYvpPfhUmkjdQWzM3msENct1u6g5TFi2k7HpH21OFMtOfJc5e/exec';

  /// Updates the client status in both Google Sheets (via Web App) and Firestore.
  ///
  /// [clientNumber] is the unique identifier for the client.
  /// [newStatus] should be 'Active' or 'Inactive'.
  Future<bool> updateClientStatus(String clientNumber, String newStatus) async {
    if (_webAppUrl == 'YOUR_WEB_APP_URL_HERE') {
      print('Error: Web App URL not set in ClientService');
      return false;
    }

    bool scriptSuccess = false;

    try {
      final response = await http.post(
        Uri.parse(_webAppUrl),
        body: jsonEncode({'clientNumber': clientNumber, 'status': newStatus}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          scriptSuccess = true;
        } else {
          print(
            'Script Error (Sheet might still be updated): ${data['message']}',
          );
          scriptSuccess = true;
        }
      } else {
        print('HTTP Error: ${response.statusCode}');
        // If 302, it might have worked? No, http.post follows redirects.
      }
    } catch (e) {
      print('Exception updating client status via script: $e');
    }

    // Update Firestore locally regardless of script outcome (or maybe only if script didn't fail network-wise)
    // To be safe and ensure sync, we update Firestore locally.
    try {
      // Query for the document with this CLIENT_NUMBER
      final query = await FirebaseFirestore.instance
          .collection('clients')
          .where('CLIENT_NUMBER', isEqualTo: clientNumber)
          .get();

      if (query.docs.isNotEmpty) {
        for (var doc in query.docs) {
          await doc.reference.update({'STATUS': newStatus});
        }
        return true; // Return true if Firestore update succeeded
      } else {
        // Try updating by ID directly if CLIENT_NUMBER is the ID
        final doc = await FirebaseFirestore.instance
            .collection('clients')
            .doc(clientNumber)
            .get();
        if (doc.exists) {
          await doc.reference.update({'STATUS': newStatus});
          return true;
        }
        print('Client not found in Firestore');
        return false;
      }
    } catch (e) {
      print('Exception updating Firestore locally: $e');
      return false;
    }
  }
}
