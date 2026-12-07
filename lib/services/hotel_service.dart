import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/hotel_model.dart';
import '../models/room_model.dart';

class HotelService {
  final CollectionReference<Map<String, dynamic>> _hotels =
      FirebaseFirestore.instance.collection('hotels').withConverter<Map<String, dynamic>>(
            fromFirestore: (snap, _) => snap.data() ?? <String, dynamic>{},
            toFirestore: (m, _) => m,
          );
  final CollectionReference<Map<String, dynamic>> _rooms =
      FirebaseFirestore.instance.collection('rooms').withConverter<Map<String, dynamic>>(
            fromFirestore: (snap, _) => snap.data() ?? <String, dynamic>{},
            toFirestore: (m, _) => m,
          );

  Future<void> addHotel(HotelModel hotel) async {
    try {
      await _hotels.doc(hotel.id).set(hotel.toMap());
    } catch (e) {
      debugPrint('Error adding hotel: $e');
      rethrow;
    }
  }

  Future<void> updateHotel(HotelModel hotel) async {
    try {
      await _hotels.doc(hotel.id).update(hotel.toMap());
    } catch (e) {
      debugPrint('Error updating hotel: $e');
      rethrow;
    }
  }

  Future<void> deleteHotel(String id) async {
    try {
      await _hotels.doc(id).delete();
    } catch (e) {
      debugPrint('Error deleting hotel: $e');
      rethrow;
    }
  }

  Future<QuerySnapshot<Map<String, dynamic>>> getHotelsPaginated({
    DocumentSnapshot<Map<String, dynamic>>? startAfter,
    int limit = 10,
    String? searchQuery,
  }) async {
    try {
      Query<Map<String, dynamic>> q = _hotels;
      q = q.orderBy('rating', descending: true).limit(limit);
      if (searchQuery != null && searchQuery.trim().isNotEmpty) {
        final queryText = searchQuery.trim();
        q = q
            .where('name', isGreaterThanOrEqualTo: queryText)
            .where('name', isLessThanOrEqualTo: '$queryText\uf8ff');
      }
      if (startAfter != null) {
        q = q.startAfterDocument(startAfter);
      }
      return await q.get();
    } catch (e) {
      debugPrint('Error fetching hotels: $e');
      rethrow;
    }
  }

  Future<HotelModel?> getHotelById(String id) async {
    try {
      final doc = await _hotels.doc(id).get();
      if (!doc.exists) return null;
      final data = doc.data()!;
      return HotelModel.fromMap(data, id: doc.id);
    } catch (e) {
      debugPrint('Error fetching hotel: $e');
      return null;
    }
  }

  Future<List<RoomModel>> getRoomsByHotel(String hotelId) async {
    try {
      final snapshot = await _rooms.where('hotelId', isEqualTo: hotelId).get();
      return snapshot.docs.map((doc) => RoomModel.fromMap(doc.data())).toList();
    } catch (e) {
      debugPrint('Error fetching rooms: $e');
      return [];
    }
  }
}