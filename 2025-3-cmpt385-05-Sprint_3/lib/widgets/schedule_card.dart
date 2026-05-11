import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/schedule_model.dart';

class ScheduleCard extends StatelessWidget {
  final ScheduleModel schedule;

  const ScheduleCard({super.key, required this.schedule});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min, // Important for dialogs/captures
          children: [
            const Text(
              'Pickup Schedule',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            _buildInfoRow(
              Icons.location_on,
              schedule.site,
              onTap: () => _launchMaps(schedule.site),
            ),
            _buildInfoRow(Icons.access_time, schedule.pickupTime),
            const Divider(),
            const Text(
              'Contact:',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            _buildInfoRow(Icons.person, schedule.contactName),
            _buildInfoRow(
              Icons.email,
              schedule.contactEmail,
              onTap: () => _launchEmail(schedule.contactEmail),
            ),
            _buildInfoRow(
              Icons.phone,
              schedule.contactPhone.toString(),
              onTap: () => _launchPhone(schedule.contactPhone.toString()),
            ),
            const Divider(),
            const Text('Dates:', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 5),
            _buildMonthsGrid(schedule.monthDates),
          ],
        ),
      ),
    );
  }

  Future<void> _launchEmail(String email) async {
    final Uri emailLaunchUri = Uri(scheme: 'mailto', path: email);
    if (await canLaunchUrl(emailLaunchUri)) {
      await launchUrl(emailLaunchUri);
    }
  }

  Future<void> _launchPhone(String phone) async {
    final Uri phoneLaunchUri = Uri(scheme: 'tel', path: phone);
    if (await canLaunchUrl(phoneLaunchUri)) {
      await launchUrl(phoneLaunchUri);
    }
  }

  Future<void> _launchMaps(String location) async {
    final encodedLocation = Uri.encodeComponent(location);
    final Uri mapsUri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=$encodedLocation',
    );

    try {
      await launchUrl(mapsUri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('Could not launch maps: $e');
    }
  }

  Widget _buildInfoRow(IconData icon, String text, {VoidCallback? onTap}) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4.0),
        child: Row(
          children: [
            Icon(
              icon,
              size: 16,
              color: onTap != null ? Colors.green.shade700 : Colors.grey[600],
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: onTap != null
                    ? TextStyle(
                        color: Colors.green.shade700,
                        decoration: TextDecoration.underline,
                      )
                    : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMonthsGrid(Map<String, String> monthDates) {
    final entries = monthDates.entries.toList();
    final rows = <Widget>[];

    DateTime? nextUpcomingDate;
    for (var entry in entries) {
      final monthDate = _parseMonthYear(entry.key);

      if (monthDate != null) {
        final dayList = entry.value
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();

        for (var day in dayList) {
          final dayNum = int.tryParse(day);
          if (dayNum != null) {
            final date = DateTime(monthDate.year, monthDate.month, dayNum);
            final now = DateTime.now();
            final today = DateTime(now.year, now.month, now.day);

            if (date.isAfter(today) || date.isAtSameMomentAs(today)) {
              if (nextUpcomingDate == null || date.isBefore(nextUpcomingDate)) {
                nextUpcomingDate = date;
              }
            }
          }
        }
      }
    }

    for (int i = 0; i < entries.length; i += 2) {
      final firstMonth = entries[i];
      final secondMonth = i + 1 < entries.length ? entries[i + 1] : null;

      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _buildMonthSchedule(
                firstMonth.key,
                firstMonth.value,
                nextUpcomingDate,
              ),
            ),
            if (secondMonth != null) const SizedBox(width: 8),
            if (secondMonth != null)
              Expanded(
                child: _buildMonthSchedule(
                  secondMonth.key,
                  secondMonth.value,
                  nextUpcomingDate,
                ),
              )
            else
              const Expanded(child: SizedBox()),
          ],
        ),
      );
    }

    return Column(children: rows);
  }

  DateTime? _parseMonthYear(String monthStr) {
    final parts = monthStr.trim().split(' ');

    final monthMap = {
      'january': 1,
      'jan': 1,
      'february': 2,
      'feb': 2,
      'march': 3,
      'mar': 3,
      'april': 4,
      'apr': 4,
      'may': 5,
      'june': 6,
      'jun': 6,
      'july': 7,
      'jul': 7,
      'august': 8,
      'aug': 8,
      'september': 9,
      'sep': 9,
      'sept': 9,
      'october': 10,
      'oct': 10,
      'november': 11,
      'nov': 11,
      'december': 12,
      'dec': 12,
    };

    int? year;
    String monthName;

    if (parts.length == 2) {
      monthName = parts[0].toLowerCase();
      year = int.tryParse(parts[1]);
    } else if (parts.length == 1) {
      monthName = parts[0].toLowerCase();
      final now = DateTime.now();
      year = now.year;
    } else {
      return null;
    }

    if (year == null) return null;

    final month = monthMap[monthName];
    if (month == null) return null;

    return DateTime(year, month, 1);
  }

  Widget _buildMonthSchedule(
    String month,
    String dates,
    DateTime? nextUpcomingDate,
  ) {
    final dayList = dates
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    final monthDate = _parseMonthYear(month);
    final now = DateTime.now();
    final currentMonth = DateTime(now.year, now.month, 1);

    final isPastMonth = monthDate != null && monthDate.isBefore(currentMonth);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            month,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 14,
              color: isPastMonth ? Colors.grey : null,
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6.0,
            runSpacing: 4.0,
            children: dayList.map((day) {
              final dayNum = int.tryParse(day);
              DateTime? thisDate;
              if (dayNum != null && monthDate != null) {
                thisDate = DateTime(monthDate.year, monthDate.month, dayNum);
              }

              final today = DateTime(now.year, now.month, now.day);
              final isPast =
                  (thisDate != null && thisDate.isBefore(today)) || isPastMonth;
              final isNextUpcoming =
                  thisDate != null &&
                  nextUpcomingDate != null &&
                  thisDate.isAtSameMomentAs(nextUpcomingDate);

              return Container(
                padding: const EdgeInsets.all(8.0),
                decoration: BoxDecoration(
                  color: isPast
                      ? Colors.grey.shade300
                      : isNextUpcoming
                      ? Colors.green.shade500
                      : Colors.green.shade100,
                  shape: BoxShape.circle,
                  border: isNextUpcoming
                      ? Border.all(color: Colors.green.shade800, width: 2.5)
                      : null,
                ),
                child: Text(
                  day,
                  style: TextStyle(
                    color: isPast
                        ? Colors.grey.shade600
                        : isNextUpcoming
                        ? Colors.white
                        : Colors.green.shade800,
                    fontWeight: isNextUpcoming
                        ? FontWeight.w900
                        : FontWeight.bold,
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
