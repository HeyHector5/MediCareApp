import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicare/core/providers/firebase_providers.dart';
import 'package:medicare/models/models.dart';

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepository(ref.watch(firestoreProvider));
});

/// Document doctors/{uid} of the signed-in user, in real time.
/// It is null if there is no session or the document doesn't exist.
final currentDoctorProvider = StreamProvider<Doctor?>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(null);
  return ref
      .watch(firestoreProvider)
      .collection(Collections.doctors)
      .doc(uid)
      .snapshots()
      .map((doc) => doc.exists ? Doctor.fromFirestore(doc) : null);
});

class ProfileRepository {
  ProfileRepository(this._firestore);

  final FirebaseFirestore _firestore;

  /// Writes only the fields the user can edit (name, phone, birthDate).
  Future<void> updateProfile(AppUser user) {
    return _firestore
        .collection(Collections.users)
        .doc(user.id)
        .update(user.toProfileUpdateMap());
  }

  /// Writes only the fields the doctor can edit from their profile
  /// (description, yearsOfExperience).
  Future<void> updateDoctorProfile(Doctor doctor) {
    return _firestore.collection(Collections.doctors).doc(doctor.id).update({
      'description': doctor.description,
      'yearsOfExperience': doctor.yearsOfExperience,
    });
  }
}
