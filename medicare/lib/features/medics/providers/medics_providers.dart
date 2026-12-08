import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicare/core/providers/firebase_providers.dart';
import 'package:medicare/models/models.dart';

/// Specialties ordered by `order`, updated in real time.
final specialtiesProvider = StreamProvider<List<Specialty>>((ref) {
  return ref
      .watch(firestoreProvider)
      .collection(Collections.specialties)
      .orderBy('order')
      .snapshots()
      .map((snapshot) => snapshot.docs.map(Specialty.fromFirestore).toList());
});

/// Active doctors, optionally filtered by specialty, sorted by name.
/// The sorting is done here, not in the query, so no composite index is needed.
final doctorsProvider = StreamProvider.family<List<Doctor>, String?>((
  ref,
  specialtyId,
) {
  var query = ref
      .watch(firestoreProvider)
      .collection(Collections.doctors)
      .where('active', isEqualTo: true);
  if (specialtyId != null) {
    query = query.where('specialtyId', isEqualTo: specialtyId);
  }
  return query.snapshots().map((snapshot) {
    final doctors = snapshot.docs.map(Doctor.fromFirestore).toList();
    doctors.sort((a, b) => a.name.compareTo(b.name));
    return doctors;
  });
});

/// One doctor by id. Emits null if the document does not exist.
final doctorProvider = StreamProvider.family<Doctor?, String>((ref, doctorId) {
  return ref
      .watch(firestoreProvider)
      .collection(Collections.doctors)
      .doc(doctorId)
      .snapshots()
      .map((doc) => doc.exists ? Doctor.fromFirestore(doc) : null);
});

/// Times ("HH:mm") already booked for a doctor on a date ("yyyy-MM-dd").
final bookedTimesProvider =
    StreamProvider.family<Set<String>, ({String doctorId, String date})>((
      ref,
      key,
    ) {
      return ref
          .watch(firestoreProvider)
          .collection(Collections.bookedSlots)
          .where('doctorId', isEqualTo: key.doctorId)
          .where('date', isEqualTo: key.date)
          .snapshots()
          .map(
            (snapshot) => snapshot.docs
                .map((doc) => BookedSlot.fromFirestore(doc).time)
                .toSet(),
          );
    });

/// Lowercase and remove accents so "maria" finds "María". Used by the search
/// boxes of the doctors and patients lists.
String normalizeForSearch(String text) {
  const from = 'áéíóúüñ';
  const to = 'aeiouun';
  var result = text.toLowerCase();
  for (var i = 0; i < from.length; i++) {
    result = result.replaceAll(from[i], to[i]);
  }
  return result;
}
