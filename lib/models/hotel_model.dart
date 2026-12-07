class HotelModel {
  final String id;
  final String name;
  final String address;
  final String description;
  final List<String> amenities;
  final List<String> images;
  final String? coverImage;
  final double rating;
  final bool isPopular;
  final bool isNew;
  final double avgPrice;
  final double basePrice;
  final double taxRate;
  final int availableRooms;

  const HotelModel({
    required this.id,
    required this.name,
    required this.address,
    this.description = '',
    this.amenities = const [],
    this.images = const [],
    this.coverImage,
    this.rating = 0.0,
    this.isPopular = false,
    this.isNew = false,
    this.avgPrice = 0.0,
    this.basePrice = 0.0,
    this.taxRate = 0.0,
    this.availableRooms = 0,
  })  : assert(name.length > 0),
        assert(rating >= 0 && rating <= 5),
        assert(basePrice >= 0),
        assert(taxRate >= 0),
        assert(availableRooms >= 0);

  factory HotelModel.fromMap(Map<String, dynamic> map, {required String id}) {
    return HotelModel(
      id: id,
      name: map['name']?.toString() ?? '',
      address: map['address']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
      amenities:
          (map['amenities'] as List<dynamic>? ?? []).map((e) => e.toString()).toList(),
      images: (map['images'] as List<dynamic>? ?? []).map((e) => e.toString()).toList(),
      coverImage: map['coverImage']?.toString(),
      rating: (map['rating'] as num?)?.toDouble() ?? 0.0,
      isPopular: map['isPopular'] == true,
      isNew: map['isNew'] == true,
      avgPrice: (map['avgPrice'] as num?)?.toDouble() ?? 0.0,
      basePrice: (map['basePrice'] as num?)?.toDouble() ?? 0.0,
      taxRate: (map['taxRate'] as num?)?.toDouble() ?? 0.0,
      availableRooms: (map['availableRooms'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name,
        'address': address,
        'description': description,
        'amenities': amenities,
        'images': images,
        'coverImage': coverImage,
        'rating': rating,
        'isPopular': isPopular,
        'isNew': isNew,
        'avgPrice': avgPrice,
        'basePrice': basePrice,
        'taxRate': taxRate,
        'availableRooms': availableRooms,
      };

  double get priceWithTax => basePrice + (basePrice * taxRate);

  HotelModel copyWith({
    String? name,
    String? address,
    String? description,
    List<String>? amenities,
    List<String>? images,
    String? coverImage,
    double? rating,
    bool? isPopular,
    bool? isNew,
    double? avgPrice,
    double? basePrice,
    double? taxRate,
    int? availableRooms,
  }) {
    return HotelModel(
      id: id,
      name: name ?? this.name,
      address: address ?? this.address,
      description: description ?? this.description,
      amenities: amenities ?? this.amenities,
      images: images ?? this.images,
      coverImage: coverImage ?? this.coverImage,
      rating: rating ?? this.rating,
      isPopular: isPopular ?? this.isPopular,
      isNew: isNew ?? this.isNew,
      avgPrice: avgPrice ?? this.avgPrice,
      basePrice: basePrice ?? this.basePrice,
      taxRate: taxRate ?? this.taxRate,
      availableRooms: availableRooms ?? this.availableRooms,
    );
  }
}