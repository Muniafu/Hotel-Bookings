import 'package:flutter/material.dart';
import '../models/payment_model.dart';
import '../services/payment_service.dart';

class PaymentProvider with ChangeNotifier {
  final PaymentService _paymentService;
  PaymentModel? _currentPayment;
  bool _isLoading = false;
  String? _error;

  PaymentProvider(this._paymentService);

  PaymentModel? get currentPayment => _currentPayment;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<PaymentModel?> startPayment({
    required String userId,
    required String bookingId,
    required String email,
    String? phone,
    String checkoutMethod = 'card',
  }) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final payment = await _paymentService.startPayment(
        userId: userId,
        bookingId: bookingId,
        email: email,
        phone: phone,
        checkoutMethod: checkoutMethod,
      );
      _currentPayment = payment;
      return payment;
    } catch (e) {
      _error = 'Payment error: $e';
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<PaymentModel?> confirmPayment() async {
    final payment = _currentPayment;
    if (payment == null) return null;
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final confirmed = await _paymentService.confirmPayment(payment);
      _currentPayment = confirmed;
      return confirmed;
    } catch (e) {
      _error = 'Payment verification failed: $e';
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<List<PaymentModel>> getAdminPayments([BuildContext? context]) async {
    try {
      _isLoading = true;
      notifyListeners();
      return await _paymentService.getPaymentsForAdmin();
    } catch (e) {
      _error = 'Failed to load payments: $e';
      return [];
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}