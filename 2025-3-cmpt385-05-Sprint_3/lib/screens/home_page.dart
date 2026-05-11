import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widgets/bottom_navigation_bar.dart';
import '../widgets/check_user_widget.dart';
import '../widgets/modern_app_bar.dart';
import 'profile_page.dart';
import 'admin_dashboard.dart';
import 'admin_analytics.dart';
import 'qr_scanner_page.dart';
import 'package:eatCanada/services/notifications_service.dart';
import 'package:eatCanada/screens/notifications_page.dart';
import '../models/schedule_model.dart';
import '../services/schedule_service.dart';
import '../widgets/schedule_card.dart';
import '../widgets/site_selector.dart';

/// Unified home page that adapts based on the user's role.
class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.role});

  final UserRole role;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _selectedIndex = 0;

  // Client-specific state
  final TextEditingController _clientController = TextEditingController();
  String? _qrData;
  bool _loading = true;
  String? _error;
  String? _clientName;
  String? _clientEmail;
  String? _clientId;
  String? _role;
  ScheduleModel? _schedule;

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  @override
  void initState() {
    super.initState();
    if (widget.role == UserRole.client) {
      _loadClientData();
    }
  }

  @override
  void dispose() {
    _clientController.dispose();
    super.dispose();
  }

  Future<void> _loadClientData() async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        if (!mounted) return;
        Navigator.pushNamedAndRemoveUntil(context, '/', (_) => false);
        return;
      }

      final doc = await _firestore.collection('users').doc(user.uid).get();

      if (!doc.exists) {
        if (!mounted) return;
        setState(() {
          _error = 'User document not found.';
          _loading = false;
        });
        return;
      }

      final data = doc.data()!;

      final clientId = (data['CLIENT_NUMBER'] ?? '').toString();
      final clientName = (data['name'] ?? '').toString();
      final clientEmail = (data['email'] ?? '').toString();

      if (!mounted) return;
      setState(() {
        _clientController.text = clientId;
        _qrData = clientId.isNotEmpty ? clientId : null;
        _clientName = clientName.isNotEmpty ? clientName : null;
        _clientEmail = clientEmail.isNotEmpty ? clientEmail : null;
        _loading = false;
      });

      if (clientId.isNotEmpty) {
        final schedule = await ScheduleService().getClientSchedule(clientId);
        if (mounted) {
          setState(() {
            _schedule = schedule;
          });
        }
      }
    } catch (e, st) {
      debugPrint('Error loading client doc: $e\n$st');
      if (!mounted) return;
      setState(() {
        _error = 'Failed to load client data.';
        _loading = false;
      });
    }
  }

  Future<void> _logout(BuildContext context) async {
    await _auth.signOut();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/', (_) => false);
  }

  void _generateQrFromField() {
    final text = _clientController.text.trim();
    if (text.isEmpty) return;
    setState(() => _qrData = text);
  }

  Widget _getBody() {
    switch (widget.role) {
      case UserRole.admin:
        switch (_selectedIndex) {
          case 0:
            return const AdminAnalyticsPage();
          case 1:
            return const CheckUserWidget();
          case 2:
            return const AdminDashboardPage();
          case 3:
            return const ProfilePage();
          default:
            return const Center(child: Text('Page not found'));
        }
      case UserRole.staff:
        switch (_selectedIndex) {
          case 0:
            return const AdminAnalyticsPage();
          case 1:
            return const CheckUserWidget();
          case 2:
            return const ProfilePage();
          default:
            return const Center(child: Text('Page not found'));
        }
      case UserRole.client:
        switch (_selectedIndex) {
          case 0:
            // Client home with QR code
            if (_loading) {
              return const Center(child: CircularProgressIndicator());
            }
            if (_error != null) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
              );
            }
            return SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  const SizedBox(height: 20),
                  if (_schedule != null) _buildScheduleCard(_schedule!),
                ],
              ),
            );
          case 1:
            return const ProfilePage();
          default:
            return const Center(child: Text('Page not found'));
        }
      case UserRole.volunteer:
        switch (_selectedIndex) {
          case 0:
            return SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  const Text(
                    'Welcome, Volunteer!',
                    style: TextStyle(fontSize: 22),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => ClientQRScannerPage(),
                        ),
                      );
                    },
                    child: const Text('Scan QR Code'),
                  ),
                ],
              ),
            );
          case 1:
            return const ProfilePage();
          default:
            return const Center(child: Text('Page not found'));
        }
    }
  }

  String _getAppBarTitle() {
    switch (_selectedIndex) {
      case 0:
        return 'Home';
      case 1:
        return 'Check In';
      case 2:
        return 'Dashboard';
      case 3:
        return 'Profile';
      default:
        return 'EatCanada';
    }
  }

  @override
  Widget build(BuildContext context) {
    // Determine if we should show the site selector (admin on home or check-in page)
    final bool shouldShowSiteSelector =
        (widget.role == UserRole.admin || widget.role == UserRole.staff) &&
        (_selectedIndex == 0 || _selectedIndex == 1);

    return Scaffold(
      appBar: ModernAppBar(
        title: _getAppBarTitle(),
        showTitle:
            !shouldShowSiteSelector, // Hide title when showing site selector
        // Center the site selector by placing it in a custom title widget
        customTitle: shouldShowSiteSelector ? const SiteSelector() : null,
        actions: [
          StreamBuilder<int>(
            stream: NotificationsService().getUnreadCount(
              _auth.currentUser?.uid ?? '',
            ),
            builder: (context, snapshot) {
              final unreadCount = snapshot.data ?? 0;
              return Stack(
                children: [
                  IconButton(
                    icon: const Icon(Icons.notifications),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const NotificationsPage(),
                        ),
                      );
                    },
                  ),
                  if (unreadCount > 0)
                    Positioned(
                      right: 8,
                      top: 8,
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 14,
                          minHeight: 14,
                        ),
                        child: Text(
                          '$unreadCount',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 8,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
      body: _getBody(),
      bottomNavigationBar: UnifiedBottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        role: widget.role,
      ),
    );
  }

  Widget _buildScheduleCard(ScheduleModel schedule) {
    return ScheduleCard(schedule: schedule);
  }
}
