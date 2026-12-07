class PaymentModel {
  static const List<String> statuses = ['pending', 'successful', 'failed', 'refunded'];

  final String id;
  final String bookingId;
  final String userId;
  final double amount;
  final String currency;
  final String status;
  final String paymentMethod;
  final String reference;
  final String gatewayReference;
  final bool serverVerified;
  final DateTime createdAt;
  final DateTime? completedAt;

  PaymentModel({
    required this.id,
    required this.bookingId,
    required this.userId,
    required this.amount,
    this.currency = 'KES',
    this.status = 'pending',
    required this.paymentMethod,
    required this.reference,
    this.gatewayReference = '',
    this.serverVerified = false,
    required this.createdAt,
    this.completedAt,
  })  : assert(amount >= 0, 'Payment amount cannot be negative'),
        assert(statuses.contains(status), 'Unknown payment status: $status');

  PaymentModel copyWith({
    String? id,
    String? bookingId,
    String? userId,
    double? amount,
    String? currency,
    String? status,
    String? paymentMethod,
    String? reference,
    String? gatewayReference,
    bool? serverVerified,
    DateTime? createdAt,
    DateTime? completedAt,
  }) {
    return PaymentModel(
      id: id ?? this.id,
      bookingId: bookingId ?? this.bookingId,
      userId: userId ?? this.userId,
      amount: amount ?? this.amount,
      currency: currency ?? this.currency,
      status: status ?? this.status,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      reference: reference ?? this.reference,
      gatewayReference: gatewayReference ?? this.gatewayReference,
      serverVerified: serverVerified ?? this.serverVerified,
      createdAt: createdAt ?? this.createdAt,
      completedAt: completedAt ?? this.completedAt,
    );
  }

  factory PaymentModel.fromMap(Map<String, dynamic> map) => PaymentModel(
        id: map['id']?.toString() ?? '',
        bookingId: map['bookingId']?.toString() ?? '',
        userId: map['userId']?.toString() ?? '',
        amount: (map['amount'] ?? 0).toDouble().clamp(0, double.infinity),
        currency: map['currency']?.toString() ?? 'KES',
        status: map['status']?.toString() ?? 'pending',
        paymentMethod: map['paymentMethod']?.toString() ?? '',
        reference: map['reference']?.toString() ?? '',
        gatewayReference: map['gatewayReference']?.toString() ?? '',
        serverVerified: map['serverVerified'] == true,
        createdAt: _parseDate(map['createdAt'], 'createdAt'),
        completedAt:
            map['completedAt'] == null ? null : _parseDate(map['completedAt'], 'completedAt'),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'bookingId': bookingId,
        'userId': userId,
        'amount': amount,
        'currency': currency,
        'status': status,
        'paymentMethod': paymentMethod,
        'reference': reference,
        'gatewayReference': gatewayReference,
        'serverVerified': serverVerified,
        'createdAt': createdAt.toIso8601String(),
        'completedAt': completedAt?.toIso8601String(),
      };

  static DateTime _parseDate(Object? value, String field) {
    final parsed = value == null ? null : DateTime.tryParse(value.toString());
    if (parsed == null) {
      throw FormatException('PaymentModel: missing or invalid "$field"');
    }
    return parsed;
  }
}