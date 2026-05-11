import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/site_model.dart';

class SiteService {
  // ---------- SINGLETON LOGIC ----------
  static final SiteService _instance = SiteService._internal();
  factory SiteService() => _instance;
  SiteService._internal() {
    _loadInitialSelectedSite();
  }
  // -------------------------------------

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static const String _selectedSiteKey = 'selected_site_id';

  // Live broadcast updates when site changes
  final StreamController<String?> _selectedSiteController =
      StreamController<String?>.broadcast();

  Stream<String?> get selectedSiteStream => _selectedSiteController.stream;

  // Load previously saved site once app starts
  Future<void> _loadInitialSelectedSite() async {
    final prefs = await SharedPreferences.getInstance();
    _selectedSiteController.add(prefs.getString(_selectedSiteKey));
  }

  // Stream all sites from Firestore (schedules collection)
  Stream<List<Site>> getSites() {
    return _firestore.collection('schedules').snapshots().map((snapshot) {
      return snapshot.docs.map((doc) {
        final data = doc.data();

        final id = data['SITE_ID']?.toString() ?? doc.id;
        final name = data['SITE']?.toString() ?? 'Unknown Site';

        // BUILD Site object with number parsed from SITE_ID
        return Site(id: id, name: name, number: int.tryParse(id) ?? 0);
      }).toList();
    });
  }

  // Read saved selected site
  Future<String?> getSelectedSiteId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_selectedSiteKey);
  }

  // Update selected site + notify listeners
  Future<void> setSelectedSiteId(String id) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_selectedSiteKey, id);

    _selectedSiteController.add(id);
  }
}
