import 'package:cloud_firestore/cloud_firestore.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // Send an invite
  Future<void> sendInvite({
    required String riderId,
    required String riderName,
    required String customerEmail,
    required String customerName,
  }) async {
    final inviteRef = _db.collection('invites').doc();
    await inviteRef.set({
      'riderId': riderId,
      'riderName': riderName,
      'customerEmail': customerEmail,
      'customerName': customerName,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // Listen to invites for a user (by email)
  Stream<QuerySnapshot> getInvitesForCustomer(String email) {
    return _db.collection('invites')
        .where('customerEmail', isEqualTo: email)
        .snapshots();
  }

  // Update invite status
  Future<void> respondInvite(String inviteId, String status) async {
    await _db.collection('invites').doc(inviteId).update({
      'status': status,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // Update location
  Future<void> updateLocation(String inviteId, String userType, GeoPoint location) async {
    final field = userType == 'rider' ? 'riderLocation' : 'customerLocation';
    await _db.collection('invites').doc(inviteId).update({
      field: location,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
