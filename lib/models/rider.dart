class Rider {
  final String id;
  final String phoneNumber;
  final String password;
  final String name;
  final String? profileImage;
  final String? vehicleImage;
  final String? vehicleRegistration;
  final String? location;
  final bool isAvailable;

  Rider({
    required this.id,
    required this.phoneNumber,
    required this.password,
    required this.name,
    this.profileImage,
    this.vehicleImage,
    this.vehicleRegistration,
    this.location,
    this.isAvailable = true,
  });

  // Convert Rider to Map for database storage
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'phoneNumber': phoneNumber,
      'password': password,
      'name': name,
      'profileImage': profileImage,
      'vehicleImage': vehicleImage,
      'vehicleRegistration': vehicleRegistration,
      'location': location,
      'isAvailable': isAvailable,
    };
  }

  // Create Rider from Map
  factory Rider.fromMap(Map<String, dynamic> map) {
    return Rider(
      id: map['id']?.toString() ?? map['rider_id']?.toString() ?? '',
      phoneNumber: map['phoneNumber']?.toString() ?? map['phone']?.toString() ?? '',
      password: map['password']?.toString() ?? '',
      name: map['name']?.toString() ?? '',
      profileImage: map['profileImage'] != null ? map['profileImage'].toString() : null,
      vehicleImage: map['vehicleImage'] != null ? map['vehicleImage'].toString() : null,
      vehicleRegistration: map['vehicleRegistration'] != null ? map['vehicleRegistration'].toString() : map['license_plate']?.toString(),
      location: map['location']?.toString(),
      isAvailable: map['isAvailable'] ?? true,
    );
  }

  // Update availability status
  Rider copyWith({bool? isAvailable}) {
    return Rider(
      id: id,
      phoneNumber: phoneNumber,
      password: password,
      name: name,
      profileImage: profileImage,
      vehicleImage: vehicleImage,
      vehicleRegistration: vehicleRegistration,
      location: location,
      isAvailable: isAvailable ?? this.isAvailable,
    );
  }
}