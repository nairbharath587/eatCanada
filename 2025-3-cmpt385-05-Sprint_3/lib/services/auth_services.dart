import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<String?> signInWithEmailOrId(String emailOrId, String password) async {
    try {
      String email = emailOrId;

      // If the user entered an ID, look up the email
      if (!emailOrId.contains('@')) {
        final query = await _firestore
            .collection('users')
            .where('idNumber', isEqualTo: emailOrId)
            .limit(1)
            .get();

        if (query.docs.isEmpty) {
          return 'No user found with that ID number.';
        }
        email = query.docs.first['email'];
      }

      final userCredential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      final uid = userCredential.user!.uid;
      final userDoc = await _firestore.collection('users').doc(uid).get();

      if (!userDoc.exists) {
        return 'User record not found.';
      }

      return userDoc['role'];
    } on FirebaseAuthException catch (e) {
      return e.message;
    } catch (e) {
      return 'Login failed. Please try again.';
    }
  }
}
