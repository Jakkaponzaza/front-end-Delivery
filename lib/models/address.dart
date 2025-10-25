class Address {
  final String id;
  final String label;
  final String street;
  final String city;
  final String postalCode;
  final double latitude;
  final double longitude;

  Address({
    this.id = '',
    required this.label,
    required this.street,
    required this.city,
    this.postalCode = '',
    required this.latitude,
    required this.longitude,
  });

  // Convert Address to Map for database storage
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'label': label,
      'street': street,
      'city': city,
      'postalCode': postalCode,
      'latitude': latitude,
      'longitude': longitude,
    };
  }

  // Create Address from Map
  factory Address.fromMap(Map<String, dynamic> map) {
    return Address(
      id: map['id']?.toString() ?? '',
      label: map['label'] ?? '',
      street: map['street'] ?? '',
      city: map['city'] ?? '',
      postalCode: map['postalCode'] ?? '',
      latitude: (map['latitude'] ?? 0.0).toDouble(),
      longitude: (map['longitude'] ?? 0.0).toDouble(),
    );
  }

  @override
  String toString() {
    return '$label: $street, $city';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Address &&
        other.id == id &&
        other.label == label &&
        other.street == street &&
        other.city == city &&
        other.postalCode == postalCode &&
        other.latitude == latitude &&
        other.longitude == longitude;
  }

  @override
  int get hashCode {
    return id.hashCode ^
        label.hashCode ^
        street.hashCode ^
        city.hashCode ^
        postalCode.hashCode ^
        latitude.hashCode ^
        longitude.hashCode;
  }
}