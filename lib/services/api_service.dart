import 'dart:convert';
import 'package:http/http.dart' as http;

class ApiService {
  // Production API URL - ใส่ URL ของ backend server ที่ deploy แล้ว
  static const String baseUrl = 'https://back-end-delivery.onrender.com';
  
  // Timeout settings
  static const Duration _timeout = Duration(seconds: 60);
  static const Duration _longTimeout = Duration(seconds: 90);
  
  // Helper method สำหรับ retry API calls with rate limiting support
  static Future<T> _retryApiCall<T>(
    Future<T> Function() apiCall,
    {int maxRetries = 2}
  ) async {
    int attempts = 0;
    while (attempts < maxRetries) {
      try {
        return await apiCall();
      } catch (e) {
        attempts++;
        if (attempts >= maxRetries) rethrow;
        
        // Wait longer for rate limiting
        if (e.toString().contains('Rate limited') || e.toString().contains('429')) {
          await Future.delayed(Duration(seconds: 15 + (attempts * 10)));
        } else {
          await Future.delayed(Duration(seconds: attempts * 2));
        }
      }
    }
    throw Exception();
  }
  
  // Register a new user with the exact format you specified
  static Future<Map<String, dynamic>?> registerUser({
    required String username,
    required String phone,
    required String password,
    String? profileImage,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/register'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'username': username,
          'phone': phone,
          'password': password,
          'profile_image': profileImage, // Base64 encoded image
        }),
      ).timeout(_timeout);
      
      if (response.statusCode == 201) {
        final responseBody = jsonDecode(response.body);
        // If the response contains a user object, return it
        if (responseBody['user'] != null) {
          return responseBody['user'];
        }
        // Otherwise return the entire response
        return responseBody;
      } else {
        print('Failed to register user: ${response.statusCode}');
        print('Response body: ${response.body}');
        // Return error information
        try {
          final errorBody = jsonDecode(response.body);
          return {'error': true, 'message': errorBody['error']};
        } catch (e) {
          return {'error': true, 'message': 'Registration failed with status: ${response.statusCode}'};
        }
      }
    } catch (e) {
      print('Error registering user: $e');
      return {'error': true, 'message': 'Connection error: $e'};
    }
  }
  
  // Register a new rider with the format you specified
  static Future<Map<String, dynamic>?> registerRider({
    required String name,
    required String phone,
    required String password,
    String? profileImage,
    String? vehicleImage,
    String? licensePlate,
    String? location,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/register/rider'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'name': name,
          'phone': phone,
          'password': password,
          'profile_image': profileImage, // Base64 encoded image
          'vehicle_image': vehicleImage, // Base64 encoded image
          'license_plate': licensePlate,
          'location': location,
        }),
      );
      
      if (response.statusCode == 201) {
        final responseBody = jsonDecode(response.body);
        // If the response contains a rider object, return it
        if (responseBody['rider'] != null) {
          return responseBody['rider'];
        }
        // Otherwise return the entire response
        return responseBody;
      } else {
        print('Failed to register rider: ${response.statusCode}');
        print('Response body: ${response.body}');
        // Return error information
        try {
          final errorBody = jsonDecode(response.body);
          return {'error': true, 'message': errorBody['error']};
        } catch (e) {
          return {'error': true, 'message': 'Registration failed with status: ${response.statusCode}'};
        }
      }
    } catch (e) {
      print('Error registering rider: $e');
      return {'error': true, 'message': 'Connection error: $e'};
    }
  }
  
  // Login as user with retry mechanism
  static Future<Map<String, dynamic>?> loginUser({
    required String phone,
    required String password,
  }) async {
    return await _retryApiCall(() async {
      final response = await http.post(
        Uri.parse('$baseUrl/api/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'phone': phone,
          'password': password,
        }),
      ).timeout(_timeout);
      
      if (response.statusCode == 200) {
        final responseBody = jsonDecode(response.body);
        // If the response contains a user object, return it
        if (responseBody['user'] != null) {
          return responseBody['user'];
        }
        // Otherwise return the entire response
        return responseBody;
      } else if (response.statusCode == 429) {
        // Rate limited - wait and retry
        await Future.delayed(Duration(seconds: 10));
        throw Exception();
      } else {
        // Return error information
        try {
          final errorBody = jsonDecode(response.body);
          return {'error': true, 'message': errorBody['error']};
        } catch (e) {
          return {'error': true, 'message': 'Login failed with status: ${response.statusCode}'};
        }
      }
    }, maxRetries: 3).catchError((e) {
      return {'error': true, 'message': 'Connection error: $e'};
    });
  }
  
  // Login as rider with retry mechanism
  static Future<Map<String, dynamic>?> loginRider({
    required String phone,
    required String password,
  }) async {
    return await _retryApiCall(() async {
      final response = await http.post(
        Uri.parse('$baseUrl/api/login/rider'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'phone': phone,
          'password': password,
        }),
      ).timeout(_timeout);
      
      if (response.statusCode == 200) {
        final responseBody = jsonDecode(response.body);
        // If the response contains a rider object, return it
        if (responseBody['rider'] != null) {
          return responseBody['rider'];
        }
        // Otherwise return the entire response
        return responseBody;
      } else if (response.statusCode == 429) {
        // Rate limited - wait and retry
        await Future.delayed(Duration(seconds: 10));
        throw Exception('Rate limited - retrying');
      } else {
        // Return error information
        try {
          final errorBody = jsonDecode(response.body);
          return {'error': true, 'message': errorBody['error']};
        } catch (e) {
          return {'error': true, 'message': 'Login failed with status: ${response.statusCode}'};
        }
      }
    }, maxRetries: 3).catchError((e) {
      return {'error': true, 'message': 'Connection error: $e'};
    });
  }
  
  // Fetch user data
  static Future<Map<String, dynamic>?> getUserData(String userId) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/users/$userId'),
        headers: {'Content-Type': 'application/json'},
      ).timeout(_timeout);
      
      if (response.statusCode == 200) {
        final responseBody = jsonDecode(response.body);
        return responseBody;
      } else {
        print('Failed to fetch user data: ${response.statusCode}');
        print('Response body: ${response.body}');
        // Return error information
        try {
          final errorBody = jsonDecode(response.body);
          return {'error': true, 'message': errorBody['error']};
        } catch (e) {
          return {'error': true, 'message': 'Failed to fetch user data with status: ${response.statusCode}'};
        }
      }
    } catch (e) {
      print('Error fetching user data: $e');
      return {'error': true, 'message': 'Connection error: $e'};
    }
  }
  
  // Fetch rider data
  static Future<Map<String, dynamic>?> getRiderData(String riderId) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/riders/$riderId'),
        headers: {'Content-Type': 'application/json'},
      );
      
      if (response.statusCode == 200) {
        final responseBody = jsonDecode(response.body);
        return responseBody;
      } else {
        print('Failed to fetch rider data: ${response.statusCode}');
        print('Response body: ${response.body}');
        // Return error information
        try {
          final errorBody = jsonDecode(response.body);
          return {'error': true, 'message': errorBody['error']};
        } catch (e) {
          return {'error': true, 'message': 'Failed to fetch rider data with status: ${response.statusCode}'};
        }
      }
    } catch (e) {
      print('Error fetching rider data: $e');
      return {'error': true, 'message': 'Connection error: $e'};
    }
  }
  
  // Add user address to Supabase
  static Future<Map<String, dynamic>?> addUserAddress({
    required String userId,
    required String addressText,
    required double latitude,
    required double longitude,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/users/$userId/addresses'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'member_id': userId,
          'address_text': addressText,
          'latitude': latitude,
          'longitude': longitude,
        }),
      );

      if (response.statusCode == 201) {
        final responseBody = jsonDecode(response.body);
        return responseBody;
      } else {
        print('Failed to add user address: ${response.statusCode}');
        print('Response body: ${response.body}');
        try {
          final errorBody = jsonDecode(response.body);
          return {'error': true, 'message': errorBody['error']};
        } catch (e) {
          return {'error': true, 'message': 'Failed to add address with status: ${response.statusCode}'};
        }
      }
    } catch (e) {
      print('Error adding user address: $e');
      return {'error': true, 'message': 'Connection error: $e'};
    }
  }

  // Get user addresses from Supabase
  static Future<List<Map<String, dynamic>>> getUserAddresses(String userId) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/users/$userId/addresses'),
        headers: {'Content-Type': 'application/json'},
      ).timeout(_timeout);

      if (response.statusCode == 200) {
        final List<dynamic> responseBody = jsonDecode(response.body);
        return responseBody.cast<Map<String, dynamic>>();
      } else {
        return [];
      }
    } catch (e) {
      return [];
    }
  }

  // Delete user address
  static Future<Map<String, dynamic>?> deleteUserAddress({
    required String userId,
    required String addressId,
  }) async {
    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/api/users/$userId/addresses/$addressId'),
        headers: {'Content-Type': 'application/json'},
      ).timeout(_timeout);

      if (response.statusCode == 200) {
        final responseBody = jsonDecode(response.body);
        return responseBody;
      } else {
        try {
          final errorBody = jsonDecode(response.body);
          return {'error': true, 'message': errorBody['error']};
        } catch (e) {
          return {'error': true, 'message': 'Failed to delete address'};
        }
      }
    } catch (e) {
      return {'error': true, 'message': 'Connection error: $e'};
    }
  }

  // ------------------- DELIVERIES API -------------------
  
  // Create a new parcel (แก้ไขให้ใช้ address_id แทนพิกัด)
  static Future<Map<String, dynamic>?> createDelivery({
    required String senderId, // ตอนนี้เป็น username แล้ว
    required String receiverPhoneNumber,
    required String senderAddressId, // เปลี่ยนจาก pickupAddress เป็น address_id
    required String receiverAddressId, // เปลี่ยนจาก deliveryAddress เป็น address_id
    required String itemName,
    required String itemDescription,
    String? itemImage,
  }) async {
    try {
      // หา user_id จาก username ของผู้ส่ง
      String? senderUserId;
      try {
        final users = await getAllUsers();
        final sender = users.firstWhere(
          (user) => user['username'] == senderId,
          orElse: () => <String, dynamic>{},
        );
        senderUserId = sender['user_id']?.toString();
      } catch (e) {
        // ไม่พบผู้ส่ง
      }

      if (senderUserId == null || senderUserId.isEmpty) {
        throw Exception('ไม่พบข้อมูลผู้ส่ง');
      }

      // หา user_id จากเบอร์โทรศัพท์ผู้รับ
      String? receiverId;
      try {
        final users = await getAllUsers();
        final receiver = users.firstWhere(
          (user) => user['phone'] == receiverPhoneNumber,
          orElse: () => <String, dynamic>{},
        );
        receiverId = receiver['user_id']?.toString();
      } catch (e) {
        // ไม่พบผู้รับ
      }

      if (receiverId == null || receiverId.isEmpty) {
        throw Exception('ไม่พบข้อมูลผู้รับ');
      }

      // เตรียมข้อมูลที่จะส่ง - ใช้ address_id แทนพิกัด
      final requestBody = {
        'sender_id': senderUserId,
        'receiver_id': receiverId,
        'sender_address_id': senderAddressId, // ส่ง address_id ของผู้ส่ง
        'receiver_address_id': receiverAddressId, // ส่ง address_id ของผู้รับ
        'item_name': itemName,
        'item_description': itemDescription,
        'item_image': itemImage, // ⭐ เพิ่มบรรทัดนี้
        'description': '$itemName - $itemDescription',
      };

      final response = await http.post(
        Uri.parse('$baseUrl/api/parcels'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(requestBody),
      ).timeout(_timeout);
      
      if (response.statusCode == 201) {
        final responseBody = jsonDecode(response.body);
        return responseBody;
      } else {
        print('Failed to create delivery: ${response.statusCode}');
        print('Response body: ${response.body}');
        try {
          final errorBody = jsonDecode(response.body);
          return {'error': true, 'message': errorBody['error']};
        } catch (e) {
          return {'error': true, 'message': 'Failed to create delivery with status: ${response.statusCode}'};
        }
      }
    } catch (e) {
      print('Error creating delivery: $e');
      return {'error': true, 'message': 'Connection error: $e'};
    }
  }

  // Get all parcels (แก้ไขให้ใช้ parcels API)
  static Future<List<Map<String, dynamic>>> getDeliveries() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/parcels'), // เปลี่ยนจาก deliveries เป็น parcels
        headers: {'Content-Type': 'application/json'},
      ).timeout(_timeout);
      
      if (response.statusCode == 200) {
        final List<dynamic> responseBody = jsonDecode(response.body);
        return responseBody.cast<Map<String, dynamic>>();
      } else {
        print('Failed to get deliveries: ${response.statusCode}');
        print('Response body: ${response.body}');
        return [];
      }
    } catch (e) {
      print('Error getting deliveries: $e');
      return [];
    }
  }

  // Get deliveries for a specific user
  static Future<List<Map<String, dynamic>>> getDeliveriesForUser(String userId) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/users/$userId/deliveries'),
        headers: {'Content-Type': 'application/json'},
      ).timeout(_timeout);
      
      if (response.statusCode == 200) {
        final List<dynamic> responseBody = jsonDecode(response.body);
        return responseBody.cast<Map<String, dynamic>>();
      } else {
        return [];
      }
    } catch (e) {
      return [];
    }
  }

  // Update parcel status (แก้ไขให้ใช้ parcels API)
  static Future<Map<String, dynamic>?> updateDeliveryStatus({
    required String deliveryId,
    required int status,
  }) async {
    try {
      final response = await http.patch(
        Uri.parse('$baseUrl/api/parcels/$deliveryId/status'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'status': status,
        }),
      );
      
      if (response.statusCode == 200) {
        final responseBody = jsonDecode(response.body);
        return responseBody;
      } else {
        print('Failed to update delivery status: ${response.statusCode}');
        print('Response body: ${response.body}');
        try {
          final errorBody = jsonDecode(response.body);
          return {'error': true, 'message': errorBody['error']};
        } catch (e) {
          return {'error': true, 'message': 'Failed to update status with status: ${response.statusCode}'};
        }
      }
    } catch (e) {
      print('Error updating delivery status: $e');
      return {'error': true, 'message': 'Connection error: $e'};
    }
  }

  // ------------------- PARCELS API -------------------
  
  // Create a new parcel
  static Future<Map<String, dynamic>?> createParcel({
    required String senderId,
    required String receiverId,
    required String description,
    String? itemName,
    String? itemDescription,
    String? itemImage,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/parcels'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'sender_id': senderId,
          'receiver_id': receiverId,
          'description': description,
          'status': 0, // 0 = PENDING
          'item_name': itemName,
          'item_description': itemDescription,
          'item_image': itemImage,
        }),
      );
      
      if (response.statusCode == 201) {
        final responseBody = jsonDecode(response.body);
        return responseBody;
      } else {
        print('Failed to create parcel: ${response.statusCode}');
        print('Response body: ${response.body}');
        try {
          final errorBody = jsonDecode(response.body);
          return {'error': true, 'message': errorBody['error']};
        } catch (e) {
          return {'error': true, 'message': 'Failed to create parcel with status: ${response.statusCode}'};
        }
      }
    } catch (e) {
      print('Error creating parcel: $e');
      return {'error': true, 'message': 'Connection error: $e'};
    }
  }

  // Get all parcels
  static Future<List<Map<String, dynamic>>> getParcels() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/parcels'),
        headers: {'Content-Type': 'application/json'},
      ).timeout(_timeout);
      
      if (response.statusCode == 200) {
        final List<dynamic> responseBody = jsonDecode(response.body);
        return responseBody.cast<Map<String, dynamic>>();
      } else {
        return [];
      }
    } catch (e) {
      return [];
    }
  }

  // Update parcel status
  static Future<Map<String, dynamic>?> updateParcelStatus({
    required String parcelId,
    required int status,
  }) async {
    try {
      final response = await http.patch(
        Uri.parse('$baseUrl/api/parcels/$parcelId/status'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'status': status,
        }),
      );
      
      if (response.statusCode == 200) {
        final responseBody = jsonDecode(response.body);
        return responseBody;
      } else {
        print('Failed to update parcel status: ${response.statusCode}');
        print('Response body: ${response.body}');
        try {
          final errorBody = jsonDecode(response.body);
          return {'error': true, 'message': errorBody['error']};
        } catch (e) {
          return {'error': true, 'message': 'Failed to update parcel status with status: ${response.statusCode}'};
        }
      }
    } catch (e) {
      print('Error updating parcel status: $e');
      return {'error': true, 'message': 'Connection error: $e'};
    }
  }

  // ------------------- RIDER DELIVERIES API -------------------
  
  // ดึงงานที่พร้อมให้ไรเดอร์รับ - ใช้ backend endpoint ที่มีอยู่แล้ว
  static Future<List<Map<String, dynamic>>> getAvailableDeliveries() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/deliveries/available'),
        headers: {'Content-Type': 'application/json'},
      ).timeout(_timeout);
      
      if (response.statusCode == 200) {
        final List<dynamic> responseBody = jsonDecode(response.body);
        return responseBody.cast<Map<String, dynamic>>();
      } else {
        return [];
      }
    } catch (e) {
      return [];
    }
  }
  
  // ดึงงานของไรเดอร์เฉพาะคน (งานที่ยังไม่เสร็จ)
  static Future<List<Map<String, dynamic>>> getRiderDeliveries(String riderId) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/riders/$riderId/deliveries'),
        headers: {'Content-Type': 'application/json'},
      );
      
      if (response.statusCode == 200) {
        final List<dynamic> responseBody = jsonDecode(response.body);
        return responseBody.cast<Map<String, dynamic>>();
      } else {
        return [];
      }
    } catch (e) {
      return [];
    }
  }

  // ดึงประวัติงานของไรเดอร์ (งานที่เสร็จแล้ว)
  static Future<List<Map<String, dynamic>>> getRiderHistory(String riderId) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/riders/$riderId/history'),
        headers: {'Content-Type': 'application/json'},
      );
      
      if (response.statusCode == 200) {
        final List<dynamic> responseBody = jsonDecode(response.body);
        return responseBody.cast<Map<String, dynamic>>();
      } else {
        return [];
      }
    } catch (e) {
      return [];
    }
  }

  // ไรเดอร์รับงาน - ใช้ backend endpoint ที่มีอยู่แล้ว
  static Future<Map<String, dynamic>?> acceptParcel({
    required String parcelId,
    required String riderId,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/parcels/$parcelId/accept'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'rider_id': riderId,
        }),
      ).timeout(_timeout);
      
      if (response.statusCode == 201) {
        final responseBody = jsonDecode(response.body);
        return responseBody;
      } else {
        print('Failed to accept parcel: ${response.statusCode}');
        print('Response body: ${response.body}');
        try {
          final errorBody = jsonDecode(response.body);
          return {'error': true, 'message': errorBody['error']};
        } catch (e) {
          return {'error': true, 'message': 'Failed to accept parcel with status: ${response.statusCode}'};
        }
      }
    } catch (e) {
      print('Error accepting parcel: $e');
      return {'error': true, 'message': 'Connection error: $e'};
    }
  }

  // ดึงพัสดุที่รอไรเดอร์ (status = 1)
  static Future<List<Map<String, dynamic>>> getAvailableParcels() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/parcels'),
        headers: {'Content-Type': 'application/json'},
      ).timeout(_timeout);
      
      if (response.statusCode == 200) {
        final List<dynamic> responseBody = jsonDecode(response.body);
        // กรองเฉพาะพัสดุที่รอไรเดอร์ (status = 1)
        final availableParcels = responseBody
            .where((parcel) => parcel['status'] == 1)
            .toList()
            .cast<Map<String, dynamic>>();
        
        return availableParcels;
      } else {
        return [];
      }
    } catch (e) {
      return [];
    }
  }

  // อัปเดตสถานะ delivery
  static Future<Map<String, dynamic>?> updateDeliveryStatusById({
    required String deliveryId,
    required int status,
    String? image,
  }) async {
    try {
      final Map<String, dynamic> body = {'status': status};
      if (image != null) {
        body['image'] = image;
      }
      
      final response = await http.patch(
        Uri.parse('$baseUrl/api/deliveries/$deliveryId/status'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      ).timeout(_timeout);
      
      if (response.statusCode == 200) {
        final responseBody = jsonDecode(response.body);
        return responseBody;
      } else {
        print('Failed to update delivery status: ${response.statusCode}');
        print('Response body: ${response.body}');
        try {
          final errorBody = jsonDecode(response.body);
          return {'error': true, 'message': errorBody['error']};
        } catch (e) {
          return {'error': true, 'message': 'Failed to update status with status: ${response.statusCode}'};
        }
      }
    } catch (e) {
      print('Error updating delivery status: $e');
      return {'error': true, 'message': 'Connection error: $e'};
    }
  }

  // ------------------- USERS API -------------------
  
  // Get all users
  static Future<List<Map<String, dynamic>>> getAllUsers() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/users'),
        headers: {'Content-Type': 'application/json'},
      ).timeout(_timeout);
      
      if (response.statusCode == 200) {
        final List<dynamic> responseBody = jsonDecode(response.body);
        return responseBody.cast<Map<String, dynamic>>();
      } else {
        print('Failed to get users: ${response.statusCode}');
        return [];
      }
    } catch (e) {
      print('Error getting users: $e');
      return [];
    }
  }

  // ------------------- RIDER LOCATION API -------------------
  
  // Get rider location by ID
  static Future<Map<String, dynamic>?> getRiderLocation(String riderId) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/riders/$riderId/location'),
        headers: {'Content-Type': 'application/json'},
      ).timeout(_timeout);
      
      if (response.statusCode == 200) {
        final responseBody = jsonDecode(response.body);
        return responseBody;
      } else {
        print('Failed to get rider location: ${response.statusCode}');
        return null;
      }
    } catch (e) {
      print('Error getting rider location: $e');
      return null;
    }
  }
  
  // Get all rider locations
  static Future<List<Map<String, dynamic>>> getAllRiderLocations() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/riders/locations/all'),
        headers: {'Content-Type': 'application/json'},
      ).timeout(_timeout);
      
      if (response.statusCode == 200) {
        final List<dynamic> responseBody = jsonDecode(response.body);
        return responseBody.cast<Map<String, dynamic>>();
      } else {
        print('Failed to get all rider locations: ${response.statusCode}');
        return [];
      }
    } catch (e) {
      print('Error getting all rider locations: $e');
      return [];
    }
  }
  
  // Update rider location
  static Future<Map<String, dynamic>?> updateRiderLocation({
    required String riderId,
    required double latitude,
    required double longitude,
    double? accuracy,
    double? heading,
    double? speed,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/riders/$riderId/location'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'latitude': latitude,
          'longitude': longitude,
          'accuracy': accuracy,
          'heading': heading,
          'speed': speed,
        }),
      ).timeout(_timeout);
      
      if (response.statusCode == 200) {
        final responseBody = jsonDecode(response.body);
        return responseBody;
      } else {
        // Handle specific error cases
        try {
          final errorBody = jsonDecode(response.body);
          return {'error': true, 'message': errorBody['error']};
        } catch (e) {
          return {'error': true, 'message': 'Failed to update rider location with status: ${response.statusCode}'};
        }
      }
    } catch (e) {
      return {'error': true, 'message': 'Connection error: $e'};
    }
  }

  // Update delivery status with image
  static Future<Map<String, dynamic>?> updateDeliveryStatusWithImage({
    required String parcelId,
    required int status,
    required String image,
  }) async {
    try {
      final response = await http.patch(
        Uri.parse('$baseUrl/api/parcels/$parcelId/status'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'status': status,
          'image': image,
        }),
      ).timeout(_timeout);
      
      if (response.statusCode == 200) {
        final responseBody = jsonDecode(response.body);
        return responseBody;
      } else {
        print('Failed to update delivery status with image: ${response.statusCode}');
        print('Response body: ${response.body}');
        try {
          final errorBody = jsonDecode(response.body);
          return {'error': true, 'message': errorBody['error']};
        } catch (e) {
          return {'error': true, 'message': 'Failed to update status with status: ${response.statusCode}'};
        }
      }
    } catch (e) {
      print('Error updating delivery status with image: $e');
      return {'error': true, 'message': 'Connection error: $e'};
    }
  }

}
