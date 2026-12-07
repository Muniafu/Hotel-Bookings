class BookingModel {
  static const List<String> statuses = ['pending', 'confirmed', 'cancelled', 'completed'];

  final String id;
  final String userId;
  final String hotelId;
  final String roomId;
  final DateTime checkIn;
  final DateTime checkOut;
  final int guests;
  final double totalPrice;
  final String status;
  final String paymentId;

  BookingModel({
    required this.id,
    required this.userId,
    required this.hotelId,
    required this.roomId,
    required this.checkIn,
    required this.checkOut,
    required this.guests,
    required this.totalPrice,
    required this.status,
    required this.paymentId,
  })  : assert(guests >= 1, 'A booking needs at least one guest'),
        assert(!checkOut.isBefore(checkIn), 'checkOut cannot be before checkIn');

  int get nights => checkOut.difference(checkIn).inDays;

  bool get isActive => status == 'confirmed' || status == 'pending';

  factory BookingModel.fromMap(Map<String, dynamic> map) => BookingModel(
        id: map['id']?.toString() ?? '',
        userId: map['userId']?.toString() ?? '',
        hotelId: map['hotelId']?.toString() ?? '',
        roomId: map['roomId']?.toString() ?? '',
        checkIn: _parseDate(map['checkIn'], 'checkIn'),
        checkOut: _parseDate(map['checkOut'], 'checkOut'),
        guests: (map['guests'] ?? 1).toInt().clamp(1, 100),
        totalPrice: (map['totalPrice'] ?? 0).toDouble().clamp(0, double.infinity),
        status: map['status']?.toString() ?? 'pending',
        paymentId: map['paymentId']?.toString() ?? '',
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'userId': userId,
        'hotelId': hotelId,
        'roomId': roomId,
        'checkIn': checkIn.toIso8601String(),
        'checkOut': checkOut.toIso8601String(),
        'guests': guests,
        'totalPrice': totalPrice,
        'status': status,
        'paymentId': paymentId,
      };

  static DateTime _parseDate(Object? value, String field) {
    final parsed = value == null ? null : DateTime.tryParse(value.toString());
    if (parsed == null) {
      throw FormatException('BookingModel: missing or invalid "$field"');
    }
    return parsed;
  }
}