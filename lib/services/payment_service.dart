import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import '../models/payment_model.dart';

class PaymentService {
  final String baseUrl;
  final String callbackUrl;

  PaymentService({
    required this.baseUrl,
    this.callbackUrl = 'https://hotel-bookings-payments.vercel.app',
  });

  Future<Map<String, String>> _headers() async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) throw Exception('You must be signed in to pay.');
    return {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'};
  }

  Future<PaymentModel> startPayment({
    required String userId,
    required String bookingId,
    required String email,
    String? phone,
    required String checkoutMethod,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/initialize-payment'),
      headers: await _headers(),
      body: jsonEncode({
        'bookingId': bookingId,
        'email': email,
        'phone': phone,
        'callbackUrl': callbackUrl,
      }),
    );
    final body = response.body.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(body['error'] ?? 'Payment initialization failed (${response.statusCode}).');
    }

    final reference = body['reference'] as String;
    final payment = PaymentModel(
      id: reference,
      bookingId: bookingId,
      userId: userId,
      amount: 0,
      currency: 'KES',
      status: 'pending',
      paymentMethod: checkoutMethod,
      reference: reference,
      createdAt: DateTime.now(),
    );
    await _savePayment(payment);

    final uri = Uri.parse(body['authorizationUrl'] as String);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      throw Exception('Could not open the payment page.');
    }
    return payment;
  }

  Future<PaymentModel> confirmPayment(PaymentModel payment) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/verify-payment'),
      headers: await _headers(),
      body: jsonEncode({'reference': payment.reference}),
    );
    final body = response.body.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(body['error'] ?? 'Payment verification failed (${response.statusCode}).');
    }

    final verified = body['verified'] == true;
    final updated = verified
        ? await _loadServerPayment(payment.reference)
        : payment.copyWith(status: 'failed', completedAt: DateTime.now());
    if (!verified) await _savePayment(updated);
    return updated;
  }

  Future<PaymentModel> _loadServerPayment(String reference) async {
    final doc = await FirebaseFirestore.instance.collection('payments').doc(reference).get();
    if (doc.exists) return PaymentModel.fromMap(doc.data()!);
    throw StateError('Verified payment $reference not found in Firestore.');
  }

  Future<void> _savePayment(PaymentModel payment) async {
    try {
      await FirebaseFirestore.instance
          .collection('payments')
          .doc(payment.id)
          .set(payment.toMap(), SetOptions(merge: true));
    } catch (e) {
      debugPrint('Error saving payment: $e');
      rethrow;
    }
  }

  Future<List<PaymentModel>> getPaymentsForAdmin() async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('payments')
          .orderBy('createdAt', descending: true)
          .get();
      return snapshot.docs.map((doc) => PaymentModel.fromMap(doc.data())).toList();
    } catch (e) {
      debugPrint('Error fetching payments: $e');
      return [];
    }
  }
}