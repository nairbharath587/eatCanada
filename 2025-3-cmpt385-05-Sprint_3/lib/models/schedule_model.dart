class ScheduleModel {
  final String pickupTime;
  final String site;
  final int siteId;
  final String contactEmail;
  final String contactName;
  final dynamic contactPhone;
  final Map<String, String> monthDates;

  ScheduleModel({
    required this.pickupTime,
    required this.site,
    required this.siteId,
    required this.contactEmail,
    required this.contactName,
    required this.contactPhone,
    required this.monthDates,
  });

  factory ScheduleModel.fromMap(Map<String, dynamic> data) {
    final pickupTime = data['PICKUP_TIME']?.toString() ?? '';
    final site = data['SITE']?.toString() ?? '';
    final siteId =
        int.tryParse(data['FOOD_DISTRIBUTION_SITE']?.toString() ?? '0') ?? 0;
    final contactEmail = data['CONTACT_EMAIL']?.toString() ?? '';
    final contactName = data['CONTACT_NAME']?.toString() ?? '';
    final contactPhone = data['CONTACT_PHONE'];

    final monthDates = <String, String>{};
    final months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];

    for (var month in months) {
      if (data.containsKey(month)) {
        monthDates[month] = data[month]?.toString() ?? '';
      }
    }

    return ScheduleModel(
      pickupTime: pickupTime,
      site: site,
      siteId: siteId,
      contactEmail: contactEmail,
      contactName: contactName,
      contactPhone: contactPhone,
      monthDates: monthDates,
    );
  }
}
