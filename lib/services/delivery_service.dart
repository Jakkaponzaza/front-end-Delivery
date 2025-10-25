import 'dart:async';
import 'package:delivery_app/models/delivery.dart';
import 'package:delivery_app/models/user.dart';
import 'package:delivery_app/models/address.dart';
import 'package:delivery_app/services/api_service.dart';
// import 'package:delivery_app/services/status_manager.dart'; // ลบแล้ว

class DeliveryService {
  // Cache for deliveries
  final List<Delivery> _deliveries = [];
  
  // Stream controller for real-time updates
  final StreamController<List<Delivery>> _deliveriesController = 
      StreamController<List<Delivery>>.broadcast();
  
  // Stream for deliveries
  Stream<List<Delivery>> get deliveriesStream => _deliveriesController.stream;

  // Create a new delivery (แก้ไขให้ใช้ address_id)
  Future<Delivery> createDelivery({
    required String senderId,
    required String receiverPhoneNumber,
    required Address pickupAddress,
    required Address deliveryAddress,
    required String itemName,
    String? itemDescription, // เปลี่ยนเป็น optional
    String? itemImage,
  }) async {
    try {
      // Call API to create delivery - ส่ง address_id แทนพิกัด
      final result = await ApiService.createDelivery(
        senderId: senderId,
        receiverPhoneNumber: receiverPhoneNumber,
        senderAddressId: pickupAddress.id, // ส่ง address_id ของผู้ส่ง
        receiverAddressId: deliveryAddress.id, // ส่ง address_id ของผู้รับ
        itemName: itemName,
        itemDescription: itemDescription ?? '', // ใช้ empty string ถ้าไม่มี
        itemImage: itemImage,
      );

      if (result != null && result['error'] != true) {
        // Create delivery object from API response
        final delivery = Delivery(
          id: result['parcel']['parcel_id']?.toString() ?? 'parcel_${DateTime.now().millisecondsSinceEpoch}',
          senderId: senderId,
          receiverPhoneNumber: receiverPhoneNumber,
          pickupAddress: pickupAddress,
          deliveryAddress: deliveryAddress,
          itemName: itemName,
          itemDescription: itemDescription ?? '', // ใช้ empty string ถ้าไม่มี
          itemImage: itemImage,
          status: DeliveryStatus.waitingForRider, // status = 1 ตาม backend
          createdAt: DateTime.now(),
        );
        
        // Update local cache
        _deliveries.add(delivery);
        _deliveriesController.add(List.unmodifiable(_deliveries));
        
        return delivery;
      } else {
        throw Exception(result?['message'] ?? 'ไม่สามารถสร้างรายการจัดส่งได้');
      }
    } catch (e) {
      print('Error in createDelivery: $e');
      throw Exception('ไม่สามารถสร้างรายการจัดส่งได้: $e');
    }
  }

  // Get deliveries for a specific user
  Future<List<Delivery>> getDeliveriesForUser(String userId) async {
    try {
      // Call API to get deliveries for user
      final deliveriesData = await ApiService.getDeliveriesForUser(userId);
      
      final deliveries = <Delivery>[];
      
      for (final data in deliveriesData) {
        try {
          // แปลงข้อมูลจาก API เป็น Delivery object
          final delivery = await _mapApiDataToDelivery(data);
          deliveries.add(delivery);
        } catch (e) {
          print('Error mapping delivery data: $e');
          // ข้าม delivery ที่มีปัญหา
          continue;
        }
      }
      
      // Update local cache
      _deliveries.clear();
      _deliveries.addAll(deliveries);
      _deliveriesController.add(List.unmodifiable(_deliveries));
      
      return deliveries;
    } catch (e) {
      print('Error getting deliveries for user: $e');
      // Return cached data if API fails
      return _deliveries
          .where((delivery) =>
              delivery.senderId == userId ||
              delivery.receiverPhoneNumber == userId)
          .toList();
    }
  }

  // Helper method to map API data to Delivery object
  Future<Delivery> _mapApiDataToDelivery(Map<String, dynamic> data) async {
    // แปลง status จากตัวเลขเป็น enum
    DeliveryStatus status;
    final statusValue = data['status'] ?? 1;
    switch (statusValue) {
      case 1:
        status = DeliveryStatus.waitingForRider;
        break;
      case 2:
        status = DeliveryStatus.riderAccepted;
        break;
      case 3:
        status = DeliveryStatus.riderPickedUp;
        break;
      case 4:
        status = DeliveryStatus.delivered;
        break;
      default:
        status = DeliveryStatus.waitingForRider;
    }

    // ดึงข้อมูลไรเดอร์จาก API response
    String? riderId;
    if (data['rider_id'] != null && data['rider_id'].toString().isNotEmpty) {
      riderId = data['rider_id'].toString();
    } else if (data['rider'] != null && data['rider']['rider_id'] != null) {
      riderId = data['rider']['rider_id'].toString();
    }
    
    print('Mapping delivery ${data['parcel_id']}: status=$statusValue, riderId=$riderId'); // Debug log

    // ใช้ที่อยู่จากข้อมูล API ที่ได้มาแล้ว
    Address pickupAddress;
    Address deliveryAddress;

    // ดึงที่อยู่ของ sender (pickup) จากข้อมูล API
    final senderData = data['sender'];
    if (senderData != null && senderData['addresses'] != null && senderData['addresses'].isNotEmpty) {
      final addressData = senderData['addresses'][0]; // ใช้ที่อยู่แรก (ล่าสุด)
      pickupAddress = Address(
        id: addressData['address_id']?.toString() ?? 'pickup_${data['parcel_id']}',
        label: 'ที่อยู่ผู้ส่ง',
        street: addressData['address_text']?.toString() ?? addressData['formatted_address']?.toString() ?? '',
        city: '',
        postalCode: '',
        latitude: (addressData['latitude'] ?? 0).toDouble(),
        longitude: (addressData['longitude'] ?? 0).toDouble(),
      );
    } else {
      pickupAddress = Address(
        id: 'pickup_${data['parcel_id']}',
        label: 'ที่อยู่ผู้ส่ง',
        street: 'ไม่ระบุที่อยู่',
        city: '',
        postalCode: '',
        latitude: 13.7563, // Default กรุงเทพฯ
        longitude: 100.5018,
      );
    }

    // ดึงที่อยู่ของ receiver (delivery) จากข้อมูล API
    final receiverData = data['receiver'];
    if (receiverData != null && receiverData['addresses'] != null && receiverData['addresses'].isNotEmpty) {
      final addressData = receiverData['addresses'][0]; // ใช้ที่อยู่แรก (ล่าสุด)
      deliveryAddress = Address(
        id: addressData['address_id']?.toString() ?? 'delivery_${data['parcel_id']}',
        label: 'ที่อยู่ผู้รับ',
        street: addressData['address_text']?.toString() ?? addressData['formatted_address']?.toString() ?? '',
        city: '',
        postalCode: '',
        latitude: (addressData['latitude'] ?? 0).toDouble(),
          longitude: (addressData['longitude'] ?? 0).toDouble(),
        );
      } else {
        deliveryAddress = Address(
          id: 'delivery_${data['parcel_id']}',
          label: 'ที่อยู่ผู้รับ',
          street: 'ไม่ระบุที่อยู่',
          city: '',
          postalCode: '',
          latitude: 13.7563, // Default กรุงเทพฯ
          longitude: 100.5018,
        );
      }

    return Delivery(
      id: data['parcel_id']?.toString() ?? '',
      senderId: data['sender']?['username']?.toString() ?? data['sender_id']?.toString() ?? 'ไม่ทราบชื่อผู้ส่ง', // ใช้ username ถ้ามี ไม่งั้นใช้ ID
      receiverPhoneNumber: data['receiver']?['username']?.toString() ?? data['receiver_id']?.toString() ?? 'ไม่ทราบชื่อผู้รับ', // ใช้ username ถ้ามี ไม่งั้นใช้ ID
      pickupAddress: pickupAddress,
      deliveryAddress: deliveryAddress,
      itemName: _extractItemName(data['description']?.toString() ?? ''),
      itemDescription: _extractItemDescription(data['description']?.toString() ?? ''),
      itemImage: data['item_image']?.toString(),
      pickupImage: data['pickup_image']?.toString(),
      deliveryImage: data['delivery_image']?.toString(),
      status: status,
      riderId: riderId, // ใช้ riderId ที่ดึงมาจากข้างบน
      createdAt: data['created_at'] != null 
          ? DateTime.tryParse(data['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      updatedAt: data['updated_at'] != null 
          ? DateTime.tryParse(data['updated_at'].toString())
          : null,
    );
  }

  // Helper method to extract item name from description
  String _extractItemName(String description) {
    if (description.contains(' - ')) {
      return description.split(' - ')[0];
    }
    return description.isNotEmpty ? description : 'ไม่ระบุชื่อสินค้า';
  }

  // Helper method to extract item description from description
  String _extractItemDescription(String description) {
    if (description.contains(' - ')) {
      final parts = description.split(' - ');
      if (parts.length > 1) {
        return parts.sublist(1).join(' - ');
      }
    }
    return description.isNotEmpty ? description : 'ไม่มีรายละเอียด';
  }

  // Get deliveries for a specific rider
  Future<List<Delivery>> getDeliveriesForRider(String riderId) async {
    // Simulate network delay
    await Future.delayed(Duration(milliseconds: 300));
    
    return _deliveries
        .where((delivery) => delivery.riderId == riderId)
        .toList();
  }

  // Get available deliveries for riders
  Future<List<Delivery>> getAvailableDeliveries() async {
    try {
      // ใช้ API endpoint ที่เฉพาะเจาะจงสำหรับงานที่พร้อมรับ
      final parcelsData = await ApiService.getAvailableDeliveries();
      print('Available parcels from API: ${parcelsData.length}'); // Debug log
      
      final availableDeliveries = <Delivery>[];
      
      for (final data in parcelsData) {
        try {
          print('Available parcel data: ${data['parcel_id']} - Status: ${data['status']}'); // Debug log
          final delivery = await _mapApiDataToDelivery(data);
          availableDeliveries.add(delivery);
          print('Successfully mapped available delivery: ${delivery.id}'); // Debug log
        } catch (e) {
          print('Error mapping available delivery data: $e');
          continue;
        }
      }
      
      print('Total available deliveries for riders: ${availableDeliveries.length}'); // Debug log
      return availableDeliveries;
    } catch (e) {
      print('Error getting available deliveries: $e');
      // Return cached data if API fails
      return _deliveries
          .where((delivery) => delivery.status == DeliveryStatus.waitingForRider)
          .toList();
    }
  }

  // Accept delivery by rider
  Future<Delivery> acceptDelivery(String deliveryId, String riderId) async {
    try {
      print('Accepting delivery: $deliveryId by rider: $riderId'); // Debug log
      
      // อัปเดต status ผ่าน API เดิม
      final result = await ApiService.updateDeliveryStatus(
        deliveryId: deliveryId,
        status: 0, // pickup_pending (delivery status)
      );
      
      if (result != null && result['error'] != true) {
        print('API update successful'); // Debug log
        
        // หา delivery ใน cache ก่อน
        final index = _deliveries.indexWhere((d) => d.id == deliveryId);
        if (index != -1) {
          final delivery = _deliveries[index].copyWith(
            status: DeliveryStatus.riderAccepted,
            riderId: riderId,
            updatedAt: DateTime.now(),
          );
          
          _deliveries[index] = delivery;
          _deliveriesController.add(List.unmodifiable(_deliveries));
          
          print('Delivery accepted successfully from cache'); // Debug log
          return delivery;
        } else {
          // ถ้าไม่มีใน cache ให้ดึงจาก API
          print('Delivery not in cache, fetching from API...'); // Debug log
          
          final parcelsData = await ApiService.getParcels();
          final parcelData = parcelsData.firstWhere(
            (p) => p['parcel_id']?.toString() == deliveryId,
            orElse: () => <String, dynamic>{},
          );
          
          if (parcelData.isNotEmpty) {
            final delivery = await _mapApiDataToDelivery(parcelData);
            
            // เพิ่มเข้า cache
            _deliveries.add(delivery);
            _deliveriesController.add(List.unmodifiable(_deliveries));
            
            print('Delivery accepted successfully from API'); // Debug log
            return delivery;
          } else {
            // สร้าง delivery object ขั้นต่ำ
            print('Creating minimal delivery object...'); // Debug log
            
            final delivery = Delivery(
              id: deliveryId,
              senderId: '',
              receiverPhoneNumber: '',
              pickupAddress: Address(
                id: 'temp_pickup',
                label: 'ที่อยู่รับสินค้า',
                street: 'รับงานสำเร็จ',
                city: '',
                postalCode: '',
                latitude: 0.0,
                longitude: 0.0,
              ),
              deliveryAddress: Address(
                id: 'temp_delivery',
                label: 'ที่อยู่ส่งสินค้า',
                street: 'รับงานสำเร็จ',
                city: '',
                postalCode: '',
                latitude: 0.0,
                longitude: 0.0,
              ),
              itemName: 'สินค้า',
              itemDescription: 'รายละเอียดสินค้า',
              status: DeliveryStatus.riderAccepted,
              riderId: riderId,
              createdAt: DateTime.now(),
              updatedAt: DateTime.now(),
            );
            
            print('Delivery accepted successfully with minimal object'); // Debug log
            return delivery;
          }
        }
      } else {
        throw Exception();
      }
    } catch (e) {
      print('Error accepting delivery: $e'); // Debug log
      throw Exception();
    }
  }

  // Update delivery status to picked up
  Future<Delivery> markAsPickedUp(String deliveryId, String? pickupImage) async {
    try {
      print('Marking delivery as picked up: $deliveryId'); // Debug log
      
      // อัปเดต status ผ่าน API เดิม
      final result = await ApiService.updateDeliveryStatus(
        deliveryId: deliveryId,
        status: 1, // picked_up (delivery status)
      );
      
      if (result != null && result['error'] != true) {
        // หาและอัปเดต delivery ใน cache
        final index = _deliveries.indexWhere((d) => d.id == deliveryId);
        if (index != -1) {
          final delivery = _deliveries[index].copyWith(
            status: DeliveryStatus.riderPickedUp,
            pickupImage: pickupImage,
            updatedAt: DateTime.now(),
          );
          
          _deliveries[index] = delivery;
          _deliveriesController.add(List.unmodifiable(_deliveries));
          
          print('Delivery marked as picked up successfully'); // Debug log
          return delivery;
        } else {
          throw Exception();
        }
      } else {
        throw Exception();
      }
    } catch (e) {
      print('Error marking delivery as picked up: $e'); // Debug log
      throw Exception();
    }
  }

  // Update delivery status to delivered
  Future<Delivery> markAsDelivered(String deliveryId, String? deliveryImage) async {
    try {
      print('Marking delivery as delivered: $deliveryId'); // Debug log
      
      // อัปเดต status ผ่าน API เดิม
      final result = await ApiService.updateDeliveryStatus(
        deliveryId: deliveryId,
        status: 2, // delivered (delivery status)
      );
      
      if (result != null && result['error'] != true) {
        // หาและอัปเดต delivery ใน cache
        final index = _deliveries.indexWhere((d) => d.id == deliveryId);
        if (index != -1) {
          final delivery = _deliveries[index].copyWith(
            status: DeliveryStatus.delivered,
            deliveryImage: deliveryImage,
            updatedAt: DateTime.now(),
          );
          
          _deliveries[index] = delivery;
          _deliveriesController.add(List.unmodifiable(_deliveries));
          
          print('Delivery marked as delivered successfully'); // Debug log
          return delivery;
        } else {
          throw Exception();
        }
      } else {
        throw Exception();
      }
    } catch (e) {
      print('Error marking delivery as delivered: $e'); // Debug log
      throw Exception();
    }
  }

  // Get a specific delivery by ID
  Future<Delivery?> getDeliveryById(String deliveryId) async {
    // Simulate network delay
    await Future.delayed(Duration(milliseconds: 300));
    
    try {
      return _deliveries.firstWhere((delivery) => delivery.id == deliveryId);
    } catch (e) {
      return null;
    }
  }



  // Close the stream controller
  void dispose() {
    _deliveriesController.close();
  }
}