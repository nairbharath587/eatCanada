import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

class ClientCardWidget extends StatelessWidget {
  final Map<String, dynamic> data;

  const ClientCardWidget({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 6,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      child: Container(
        width: double.infinity,
        height: 250,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: Colors.white,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Left side (client info)
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "${data['FIRST']} ${data['LAST']}",
                    style: const TextStyle(
                      color: Colors.black,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text("Client: ${data['clientNumber']}",
                      style: const TextStyle(color: Colors.black87)),
                  const SizedBox(height: 4),
                  Text("Phone : ${data['CONTACT_NUMBER']}",
                      style: const TextStyle(color: Colors.black87)),
                  const SizedBox(height: 2),
                  Text("Adults : ${data['ADULT'] ?? 0}",
                      style: const TextStyle(color: Colors.black87)),
                  const SizedBox(height: 2),
                  Text("Children : ${data['CHILD'] ?? 0}",
                      style: const TextStyle(color: Colors.black87)),
                  const SizedBox(height: 2),
                  Text(
                    "Site : ${data['SITE'] ?? 'Unknown'}",
                    style: const TextStyle(color: Colors.black87),
                  ),
                ],
              ),
            ),

            const SizedBox(width: 10),

            // Right side (QR + logo)
            Expanded(
              flex: 2,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Align(
                    alignment: Alignment.topRight,
                    child: QrImageView(
                      data: data['qrId'] ?? "",
                      size: 150,
                      backgroundColor: Colors.white,
                    ),
                  ),
                  Align(
                    alignment: Alignment.bottomRight,
                    child: Image.asset(
                      "assets/images/logo.png",
                      width: 60,
                      height: 60,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
