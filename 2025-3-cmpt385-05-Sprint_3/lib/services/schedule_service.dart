import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/schedule_model.dart';

class ScheduleService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<ScheduleModel?> getClientSchedule(String clientNumber) async {
    try {
      // 1. Get Client Data to find FOOD_DISTRIBUTION_SITE
      final clientDoc = await _firestore
          .collection('clients')
          .doc(clientNumber)
          .get();
      if (!clientDoc.exists) {
        print('Client document not found for number: $clientNumber');
        return null;
      }

      final data = clientDoc.data();
      if (data == null || !data.containsKey('FOOD_DISTRIBUTION_SITE')) {
        print('FOOD_DISTRIBUTION_SITE not found in client document');
        return null;
      }

      final siteId = data['FOOD_DISTRIBUTION_SITE'];

      // 2. Get Schedule Data using FOOD_DISTRIBUTION_SITE
      final scheduleDoc = await _firestore
          .collection('schedules')
          .doc(siteId.toString())
          .get();

      if (!scheduleDoc.exists) {
        print(
          'Schedule document not found for FOOD_DISTRIBUTION_SITE: $siteId',
        );
        return null;
      }

      return ScheduleModel.fromMap(scheduleDoc.data()!);
    } catch (e) {
      print('Error fetching schedule: $e');
      return null;
    }
  }
}
