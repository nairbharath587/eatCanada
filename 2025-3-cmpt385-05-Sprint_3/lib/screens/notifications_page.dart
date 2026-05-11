import 'package:eatCanada/models/notification_model.dart';
import 'package:eatCanada/services/notifications_service.dart';
import 'package:eatCanada/services/schedule_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:flutter_email_sender/flutter_email_sender.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import 'dart:ui';
import 'package:qr_flutter/qr_flutter.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  final NotificationsService _notificationsService = NotificationsService();
  final ScheduleService _scheduleService = ScheduleService();

  Future<void> _handleEmailSchedule(
    BuildContext context,
    String clientId,
  ) async {
    try {
      // 1. Fetch latest client data to get email and QR code
      final clientDoc = await FirebaseFirestore.instance
          .collection('clients')
          .doc(clientId)
          .get();

      if (!clientDoc.exists) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Client not found')));
        return;
      }

      final clientData = clientDoc.data()!;
      final email = clientData['EMAIL']?.toString() ?? '';
      final firstName = clientData['FIRST']?.toString() ?? 'Client';
      final clientNumber = clientData['CLIENT_NUMBER'];

      if (email.isEmpty) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Client has no email address')),
        );
        return;
      }

      // 2. Fetch schedule
      final schedule = await _scheduleService.getClientSchedule(clientId);
      if (schedule == null) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Schedule not found for this client')),
        );
        return;
      }

      // 3. Get QR Code Data
      String? qrData;
      if (clientNumber != null) {
        final qrSnapshot = await FirebaseFirestore.instance
            .collection('qrcodes')
            .where('CLIENT_NUMBER', isEqualTo: clientNumber)
            .limit(1)
            .get();
        if (qrSnapshot.docs.isNotEmpty) {
          qrData = qrSnapshot.docs.first.id;
        }
      }

      // 4. Generate QR Code Image
      String? qrImagePath;
      if (qrData != null) {
        qrImagePath = await _generateQrCodeImage(qrData);
      }

      // 5. Format email body
      final StringBuffer body = StringBuffer();
      body.writeln('Hello $firstName,');
      body.writeln('\nHere is your pickup schedule:\n');
      body.writeln('Location: ${schedule.site}');
      body.writeln('Time: ${schedule.pickupTime}');
      body.writeln('\nDates:');

      // Table Header
      body.writeln('Month       Date');
      body.writeln('-------     ----');

      // Table Rows
      for (var entry in schedule.monthDates.entries) {
        final month = entry.key.padRight(12);
        final dates = entry.value;
        body.writeln('$month$dates');
      }

      body.writeln('\nContact:');
      body.writeln(schedule.contactName);
      body.writeln(schedule.contactEmail);
      body.writeln(schedule.contactPhone);

      if (qrImagePath != null) {
        body.writeln('\nYour QR code is attached to this email.');
      }

      // 6. Send Email
      final Email emailToSend = Email(
        body: body.toString(),
        subject: 'Your Pickup Schedule',
        recipients: [email],
        attachmentPaths: qrImagePath != null ? [qrImagePath] : null,
        isHTML: false,
      );

      await FlutterEmailSender.send(emailToSend);
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  Future<String> _generateQrCodeImage(String data) async {
    try {
      final image = await QrPainter(
        data: data,
        version: QrVersions.auto,
        gapless: false,
        eyeStyle: const QrEyeStyle(
          eyeShape: QrEyeShape.square,
          color: Color(0xFF000000),
        ),
        dataModuleStyle: const QrDataModuleStyle(
          dataModuleShape: QrDataModuleShape.square,
          color: Color(0xFF000000),
        ),
      ).toImage(300);

      final byteData = await image.toByteData(format: ImageByteFormat.png);
      final buffer = byteData!.buffer.asUint8List();

      final tempDir = await getTemporaryDirectory();
      final tempPath = tempDir.path;
      final filePath = '$tempPath/qr_code.png';
      final file = File(filePath);
      await file.writeAsBytes(buffer);

      return filePath;
    } catch (e) {
      debugPrint('Error generating QR code image: $e');
      rethrow;
    }
  }

  @override
  void initState() {
    super.initState();
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId != null) {
      _notificationsService.cleanupOldNotifications(userId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final userId = FirebaseAuth.instance.currentUser?.uid;

    if (userId == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Notifications')),
        body: const Center(child: Text('Please log in to view notifications.')),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: StreamBuilder<List<NotificationModel>>(
        stream: _notificationsService.getNotifications(userId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          final notifications = snapshot.data ?? [];

          if (notifications.isEmpty) {
            return const Center(child: Text('No notifications yet.'));
          }

          return ListView.builder(
            itemCount: notifications.length,
            itemBuilder: (context, index) {
              final notification = notifications[index];
              return Dismissible(
                key: Key(notification.id),
                direction: DismissDirection.endToStart,
                background: Container(
                  color: Colors.red,
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 20),
                  child: const Icon(Icons.delete, color: Colors.white),
                ),
                onDismissed: (direction) {
                  _notificationsService.deleteNotification(notification.id);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Notification deleted')),
                  );
                },
                child: Card(
                  color: notification.isRead ? null : Colors.blue.shade50,
                  margin: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: ListTile(
                    title: Text(
                      notification.title,
                      style: TextStyle(
                        fontWeight: notification.isRead
                            ? FontWeight.normal
                            : FontWeight.bold,
                      ),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 4),
                        Text(notification.body),
                        const SizedBox(height: 4),
                        Text(
                          DateFormat(
                            'MMM d, y h:mm a',
                          ).format(notification.timestamp),
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    onTap: () {
                      if (!notification.isRead) {
                        _notificationsService.markAsRead(notification.id);
                      }
                    },
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (notification.data != null &&
                            notification.data!['clientId'] != null &&
                            notification.data!['type'] !=
                                'reverification_expired' &&
                            notification.data!['type'] !=
                                'reverification_upcoming')
                          IconButton(
                            icon: const Icon(Icons.email, color: Colors.green),
                            tooltip: 'Email Schedule',
                            onPressed: () => _handleEmailSchedule(
                              context,
                              notification.data!['clientId'].toString(),
                            ),
                          ),
                        if (!notification.isRead)
                          const Icon(
                            Icons.circle,
                            color: Colors.blue,
                            size: 12,
                          ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, size: 20),
                          onPressed: () {
                            _notificationsService.deleteNotification(
                              notification.id,
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
