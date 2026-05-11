import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/site_service.dart';
import '../models/site_model.dart';

class AdminAnalyticsPage extends StatefulWidget {
  const AdminAnalyticsPage({super.key});

  @override
  State<AdminAnalyticsPage> createState() => _AdminAnalyticsPageState();
}

class _AdminAnalyticsPageState extends State<AdminAnalyticsPage> {
  final SiteService _siteService = SiteService();
  late final StreamSubscription<String?> _siteSubscription;

  String _selectedSiteName = "No Site Selected";
  int? _selectedSiteNumber;

  @override
  void initState() {
    super.initState();
    _initializeSelectedSite();

    _siteSubscription = _siteService.selectedSiteStream.listen((siteId) async {
      if (!mounted) return;

      if (siteId == null) {
        setState(() {
          _selectedSiteName = "No Site Selected";
          _selectedSiteNumber = null;
        });
        return;
      }

      final sites = await _siteService.getSites().first;
      final site = sites.firstWhere(
        (s) => s.id == siteId,
        orElse: () => Site(id: siteId, name: "Unknown Site", number: 0),
      );

      setState(() {
        _selectedSiteName = site.name;
        _selectedSiteNumber = site.number;
      });
    });
  }

  Future<void> _initializeSelectedSite() async {
    final savedSiteId = await _siteService.getSelectedSiteId();
    final sites = await _siteService.getSites().first;

    if (!mounted) return;

    if (sites.isEmpty) {
      setState(() {
        _selectedSiteName = "No Site Selected";
        _selectedSiteNumber = null;
      });
      return;
    }

    if (savedSiteId != null) {
      final site = sites.firstWhere(
        (s) => s.id == savedSiteId,
        orElse: () => sites.first,
      );

      setState(() {
        _selectedSiteName = site.name;
        _selectedSiteNumber = site.number;
      });
    } else {
      final firstSite = sites.first;
      setState(() {
        _selectedSiteName = firstSite.name;
        _selectedSiteNumber = firstSite.number;
      });
    }
  }

  @override
  void dispose() {
    _siteSubscription.cancel();
    super.dispose();
  }

  // ---------------------------------------------------------------------
  // ANALYTICS WITH MISSED PICKUPS RESTORED
  // ---------------------------------------------------------------------
  Future<Map<String, int>> _loadAnalytics() async {
    if (_selectedSiteNumber == null) {
      return {
        'activeClients': 0,
        'inactiveClients': 0,
        'missedClients': 0,
        'remainingPickups': 0,
      };
    }

    final clientsRef = FirebaseFirestore.instance.collection('clients');
    final logsRef = FirebaseFirestore.instance.collection('scan_logs');

    // ACTIVE CLIENTS
    final activeClientsSnap = await clientsRef
        .where('FOOD_DISTRIBUTION_SITE', isEqualTo: _selectedSiteNumber)
        .where('STATUS', isEqualTo: 'Active')
        .get();

    final activeClients = activeClientsSnap.docs;

    // INACTIVE CLIENTS
    final inactiveClientsSnap = await clientsRef
        .where('FOOD_DISTRIBUTION_SITE', isEqualTo: _selectedSiteNumber)
        .where('STATUS', isEqualTo: 'Inactive')
        .get();

    final int inactiveClients = inactiveClientsSnap.docs.length;

    // MISSED CLIENTS COUNT
    int missedClients = 0;

    for (var doc in activeClients) {
      final data = doc.data();
      final missed = data['MISSED_PICKUPS'];

      int val;

      if (missed == null) {
        val = 0;
      } else if (missed is int) {
        val = missed;
      } else if (missed is String) {
        val = 1;
      } else if (missed is bool) {
        val = 1;
      } else {
        val = 1;
      }

      if (val > 0) {
        missedClients++;
      }
    }

    // CREATE LOOKUP FOR REMAINING PICKUPS
    final activeClientNumbers = activeClients
        .map((doc) => doc.data()['CLIENT_NUMBER'].toString())
        .toSet();

    // TODAY DATE RANGE
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day, 0, 0, 0);
    final endOfDay = startOfDay.add(const Duration(days: 1));

    // SCAN LOGS TODAY
    final logsTodaySnap = await logsRef
        .where('scannedAt', isGreaterThanOrEqualTo: startOfDay)
        .where('scannedAt', isLessThan: endOfDay)
        .get();

    int scannedToday = 0;

    for (var doc in logsTodaySnap.docs) {
      final data = doc.data();
      final clientNumber = data['clientNumber'].toString();
      if (activeClientNumbers.contains(clientNumber)) {
        scannedToday++;
      }
    }

    final remainingPickups = (activeClients.length - scannedToday).clamp(
      0,
      999999,
    );

    return {
      'activeClients': activeClients.length,
      'inactiveClients': inactiveClients,
      'missedClients': missedClients,
      'remainingPickups': remainingPickups,
    };
  }

  // ---------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, int>>(
      future: _loadAnalytics(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final data = snapshot.data!;
        final activeClients = data['activeClients']!;
        final inactiveClients = data['inactiveClients']!;
        final missedClients = data['missedClients']!;
        final remainingPickups = data['remainingPickups']!;

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Analytics Overview",
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: Colors.green,
                ),
              ),

              const SizedBox(height: 20),

              // --- SUMMARY CARDS ROW 1 ---
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _StatCard(
                    title: "Active Clients",
                    value: activeClients.toString(),
                    icon: Icons.people,
                    color: Colors.green,
                  ),
                  _StatCard(
                    title: "Inactive Clients",
                    value: inactiveClients.toString(),
                    icon: Icons.person_off,
                    color: Colors.red,
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // --- SUMMARY CARDS ROW 2 ---
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _StatCard(
                    title: "Missed Pickups",
                    value: missedClients.toString(),
                    icon: Icons.warning,
                    color: Colors.orange,
                  ),
                  _StatCard(
                    title: "Remaining Pickups",
                    value: remainingPickups.toString(),
                    icon: Icons.access_time,
                    color: Colors.blue,
                  ),
                ],
              ),

              const SizedBox(height: 30),

              // Scan History Section
              const Text(
                "Scan History",
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Colors.green,
                ),
              ),

              const SizedBox(height: 12),

              _ScanHistoryList(selectedSiteNumber: _selectedSiteNumber),
            ],
          ),
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: MediaQuery.of(context).size.width * 0.42,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 5, offset: Offset(0, 3)),
        ],
      ),
      child: Column(
        children: [
          Icon(icon, size: 34, color: color),
          const SizedBox(height: 10),
          Text(
            value,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 5),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.grey),
          ),
        ],
      ),
    );
  }
}

class _ScanHistoryList extends StatelessWidget {
  final int? selectedSiteNumber;

  const _ScanHistoryList({required this.selectedSiteNumber});

  @override
  Widget build(BuildContext context) {
    if (selectedSiteNumber == null) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16.0),
          child: Text("No site selected", style: TextStyle(color: Colors.grey)),
        ),
      );
    }

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('scan_logs')
          .where('siteId', isEqualTo: selectedSiteNumber.toString())
          .orderBy('scannedAt', descending: true)
          .limit(20)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Text(
                "Error loading scan history: ${snapshot.error}",
                style: const TextStyle(color: Colors.red),
              ),
            ),
          );
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(16.0),
              child: Text(
                "No scan history available",
                style: TextStyle(color: Colors.grey),
              ),
            ),
          );
        }

        final scanLogs = snapshot.data!.docs;

        return ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: scanLogs.length,
          itemBuilder: (context, index) {
            final log = scanLogs[index].data() as Map<String, dynamic>;
            final clientNumber = log['clientNumber'] ?? 'Unknown';
            final scannedAt = log['scannedAt'] as Timestamp?;
            final success = log['success'] ?? false;
            final siteId = log['siteId'] ?? 'Unknown';

            final dateTime = scannedAt?.toDate();
            final formattedDate = dateTime != null
                ? "${dateTime.month}/${dateTime.day}/${dateTime.year} ${dateTime.hour}:${dateTime.minute.toString().padLeft(2, '0')}"
                : "Unknown time";

            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: Icon(
                  success ? Icons.check_circle : Icons.error,
                  color: success ? Colors.green : Colors.red,
                  size: 32,
                ),
                title: Text(
                  "Client #$clientNumber",
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  "Site: $siteId • $formattedDate",
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: success
                        ? Colors.green.withOpacity(0.1)
                        : Colors.red.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    success ? "Success" : "Failed",
                    style: TextStyle(
                      color: success ? Colors.green : Colors.red,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _SchedulePlaceholderCard extends StatelessWidget {
  const _SchedulePlaceholderCard();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        title: const Text("Schedule Name"),
        subtitle: const Text("Day • Time • Site"),
        trailing: const Icon(Icons.calendar_month),
      ),
    );
  }
}
