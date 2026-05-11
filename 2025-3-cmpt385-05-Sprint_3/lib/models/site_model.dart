class Site {
  final String id; // SITE_ID as string
  final String name; // SITE (the site name)
  final int number; // <--- NEW: numeric site number for filtering

  Site({required this.id, required this.name, required this.number});

  factory Site.fromMap(Map<String, dynamic> data) {
    final id = data['SITE_ID']?.toString() ?? '';

    return Site(
      id: id,
      name: data['SITE'] ?? 'Unknown Site',
      number: int.tryParse(id) ?? 0, // <--- Convert SITE_ID to number
    );
  }
}
