import 'address.dart';

class User {
  final String id;
  final String phoneNumber;
  final String password;
  final String name;
  final String? profileImage;
  final List<Address> addresses;

  User({
    required this.id,
    required this.phoneNumber,
    required this.password,
    required this.name,
    this.profileImage,
    required this.addresses,
  });

  // Convert User to Map for database storage
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'phoneNumber': phoneNumber,
      'password': password,
      'name': name,
      'profileImage': profileImage,
      'addresses': addresses.map((address) => address.toMap()).toList(),
    };
  }

  // Create User from Map
  factory User.fromMap(Map<String, dynamic> map) {
    return User(
      id: map['id']?.toString() ?? map['user_id']?.toString() ?? '',
      phoneNumber: map['phoneNumber']?.toString() ?? map['phone']?.toString() ?? '',
      password: map['password']?.toString() ?? '',
      name: map['name']?.toString() ?? map['username']?.toString() ?? '',
      profileImage: map['profileImage'] != null ? map['profileImage'].toString() : null,
      addresses: map['addresses'] != null
          ? List<Address>.from(
              map['addresses'].map((address) => Address.fromMap(address)))
          : [],
    );
  }
}