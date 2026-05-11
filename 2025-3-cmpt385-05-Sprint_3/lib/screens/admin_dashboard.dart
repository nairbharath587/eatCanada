// lib/screens/admin_dashboard.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/client_service.dart';

class AdminDashboardPage extends StatefulWidget {
  const AdminDashboardPage({super.key});

  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends State<AdminDashboardPage> {
  // Search filters for the Users tab and Clients tab
  String _userSearch = '';
  String _clientSearch = '';

  // Service class for handling client updates (status changes, etc.)
  final ClientService _clientService = ClientService();

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2, // Two sections: App Users and Clients Database
      child: Column(
        children: [
          const TabBar(
            labelColor: Colors.green,
            unselectedLabelColor: Colors.grey,
            tabs: [
              Tab(text: 'App Users'),
              Tab(text: 'Clients Database'),
            ],
          ),
          Expanded(
            child: TabBarView(children: [_buildUsersTab(), _buildClientsTab()]),
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // USERS TAB
  // ==========================================================================
  Widget _buildUsersTab() {
    return Column(
      children: [
        _buildSearchBar(
          hint: "Search users by name, email, client number...",
          onChanged: (v) =>
              setState(() => _userSearch = v.trim().toLowerCase()),
        ),

        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance.collection('users').snapshots(),
            builder: (context, snap) {
              if (!snap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              final docs = snap.data!.docs;

              // Filter users based on search input
              final filtered = docs.where((d) {
                final data = d.data();

                final name = (data['name'] ?? '').toString().toLowerCase();
                final email = (data['email'] ?? '').toString().toLowerCase();
                final num = (data['CLIENT_NUMBER'] ?? '')
                    .toString()
                    .toLowerCase();

                if (_userSearch.isEmpty) return true;

                return name.contains(_userSearch) ||
                    email.contains(_userSearch) ||
                    num.contains(_userSearch);
              }).toList();

              if (filtered.isEmpty) {
                return const Center(child: Text("No users found"));
              }

              return ListView.builder(
                itemCount: filtered.length,
                itemBuilder: (context, i) {
                  final doc = filtered[i];
                  final data = doc.data();
                  final userId = doc.id;
                  final name = (data['name'] ?? 'No name').toString();
                  final email = (data['email'] ?? '').toString();
                  final phone = (data['phone'] ?? '').toString();
                  final role = (data['role'] ?? '').toString();
                  final clientNumber = (data['CLIENT_NUMBER'] ?? '').toString();

                  // Safe boolean handling
                  final raw = data['isActive'];
                  final isActive = raw is bool ? raw : true;

                  return Card(
                    margin: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: ListTile(
                      leading: const CircleAvatar(child: Icon(Icons.person)),
                      title: Text(name),
                      subtitle: Text(
                        'Email: $email\nPhone: $phone\nClient Number: $clientNumber\nRole: $role',
                      ),
                      isThreeLine: true,

                      // Popup menu for ADMIN & STAFF USERS ONLY
                      trailing: PopupMenuButton<String>(
                        onSelected: (value) => _handleUserActions(
                          action: value,
                          userId: userId,
                          role: role,
                          email: email,
                          clientNumber: clientNumber,
                          isActive: isActive,
                        ),
                        itemBuilder: (context) {
                          final normalizedRole = role.toLowerCase();

                          // Only staff/admin roles can change
                          final canChangeRole =
                              normalizedRole == 'admin' ||
                              normalizedRole == 'staff';

                          return [
                            if (canChangeRole)
                              const PopupMenuItem(
                                value: 'changeRole',
                                child: Text('Change role'),
                              ),
                            const PopupMenuItem(
                              value: 'resetPassword',
                              child: Text('Send password reset'),
                            ),
                            PopupMenuItem(
                              value: 'toggleActive',
                              child: Text(
                                isActive ? 'Disable account' : 'Enable account',
                              ),
                            ),
                          ];
                        },
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  // Handle user actions from the popup menu
  Future<void> _handleUserActions({
    required String action,
    required String userId,
    required String role,
    required String email,
    required String clientNumber,
    required bool isActive,
  }) async {
    final normalizedRole = role.toLowerCase();

    // Clients can NEVER be changed
    if (action == 'changeRole' && normalizedRole == 'client') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Client accounts cannot change roles.')),
      );
      return;
    }

    switch (action) {
      case 'changeRole':
        _showChangeRoleDialog(userId, role);
        break;
      case 'resetPassword':
        _sendPasswordReset(email);
        break;
      case 'toggleActive':
        _toggleActive(userId, !isActive);
        break;
    }
  }

  // ==========================================================================
  // CLIENTS TAB
  // ==========================================================================
  Widget _buildClientsTab() {
    return Column(
      children: [
        _buildSearchBar(
          hint: "Search clients by name or number...",
          onChanged: (v) =>
              setState(() => _clientSearch = v.trim().toLowerCase()),
        ),

        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance
                .collection('clients')
                .snapshots(),
            builder: (context, snap) {
              if (!snap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              final docs = snap.data!.docs;

              // Filter client list
              final filtered = docs.where((d) {
                final data = d.data();

                final first = (data['FIRST'] ?? '').toString().toLowerCase();
                final last = (data['LAST'] ?? '').toString().toLowerCase();
                final number = (data['CLIENT_NUMBER'] ?? '')
                    .toString()
                    .toLowerCase();

                if (_clientSearch.isEmpty) return true;

                return first.contains(_clientSearch) ||
                    last.contains(_clientSearch) ||
                    number.contains(_clientSearch);
              }).toList();

              if (filtered.isEmpty) {
                return const Center(child: Text("No clients found"));
              }

              return ListView.builder(
                itemCount: filtered.length,
                itemBuilder: (context, i) {
                  final doc = filtered[i];
                  final data = doc.data();

                  final clientNumber = doc.id;
                  final first = (data['FIRST'] ?? '').toString();
                  final last = (data['LAST'] ?? '').toString();
                  final status = (data['STATUS'] ?? 'Active').toString();

                  final isInactive = status.toLowerCase() == 'inactive';

                  return Card(
                    margin: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: isInactive
                            ? Colors.grey
                            : Colors.green,
                        child: Icon(
                          isInactive ? Icons.person_off : Icons.person,
                          color: Colors.white,
                        ),
                      ),
                      title: Text('$first $last'),
                      subtitle: Text(
                        "Client #: $clientNumber\nStatus: $status",
                      ),
                      isThreeLine: true,

                      trailing: PopupMenuButton<String>(
                        onSelected: (value) {
                          if (value == 'toggleStatus') {
                            _toggleClientStatus(clientNumber, status);
                          }
                          if (value == 'regenerateQR') {
                            _regenerateQRCode(clientNumber);
                          }
                        },
                        itemBuilder: (context) => [
                          PopupMenuItem(
                            value: 'toggleStatus',
                            child: Text(
                              isInactive ? 'Set to Active' : 'Set to Inactive',
                            ),
                          ),
                          const PopupMenuItem(
                            value: 'regenerateQR',
                            child: Text('Regenerate QR Code'),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  // ==========================================================================
  // SHARED WIDGETS + SUPPORT FUNCTIONS
  // ==========================================================================
  Widget _buildSearchBar({
    required String hint,
    required Function(String) onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.all(12.0),
      child: TextField(
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search),
          hintText: hint,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        ),
        onChanged: onChanged,
      ),
    );
  }

  Future<void> _toggleClientStatus(
    String clientNumber,
    String currentStatus,
  ) async {
    final newStatus = currentStatus.toLowerCase() == 'active'
        ? 'Inactive'
        : 'Active';

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text("Updating status...")));

    final success = await _clientService.updateClientStatus(
      clientNumber,
      newStatus,
    );

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? "Updated $clientNumber to $newStatus"
              : "Failed to update status",
        ),
      ),
    );
  }

  Future<void> _showChangeRoleDialog(String uid, String currentRole) async {
    final roles = ['admin', 'staff'];
    String newRole = currentRole;

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Change Role'),
        content: DropdownButtonFormField<String>(
          value: roles.contains(newRole) ? newRole : null,
          items: roles
              .map((r) => DropdownMenuItem(value: r, child: Text(r)))
              .toList(),
          onChanged: (v) => newRole = v ?? currentRole,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              await FirebaseFirestore.instance
                  .collection('users')
                  .doc(uid)
                  .update({'role': newRole});

              if (!context.mounted) return;
              Navigator.pop(context);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _toggleActive(String uid, bool enable) async {
    await FirebaseFirestore.instance.collection('users').doc(uid).update({
      'isActive': enable,
    });

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(enable ? "Enabled" : "Disabled")));
  }

  Future<void> _regenerateQRCode(String clientNumber) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Regenerate QR Code?'),
        content: Text("This will delete the old QR code for $clientNumber."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Regenerate'),
          ),
        ],
      ),
    );

    if (ok != true) return;

    try {
      final existing = await FirebaseFirestore.instance
          .collection('qrcodes')
          .where('CLIENT_NUMBER', isEqualTo: clientNumber)
          .get();

      for (var doc in existing.docs) {
        await doc.reference.delete();
      }

      await FirebaseFirestore.instance.collection('qrcodes').add({
        'CLIENT_NUMBER': clientNumber,
        'createdAt': FieldValue.serverTimestamp(),
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("QR regenerated for $clientNumber")),
      );
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Error: $e")));
    }
  }

  Future<void> _sendPasswordReset(String email) async {
    if (email.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("No email on file.")));
      return;
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Send password reset?"),
        content: Text("Send a reset email to $email?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Send"),
          ),
        ],
      ),
    );

    if (ok != true) return;

    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Reset email sent to $email")));
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Error: $e")));
    }
  }
}
