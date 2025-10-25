import 'user.dart';
import 'address.dart';

enum DeliveryStatus {
  waitingForRider, // [1] รอไรเดอร์มารับสินค้า
  riderAccepted, // [2] ไรเดอร์รับงาน (กำลังเดินทางมารับสินค้า)
  riderPickedUp, // [3] ไรเดอร์รับสินค้าแล้วและกำลังเดินทางไปส่ง
  delivered, // [4] ไรเดอร์นำส่งสินค้าแล้ว
}

class Delivery {
  final String id;
  final String senderId;
  final String receiverPhoneNumber;
  final Address pickupAddress;
  final Address deliveryAddress;
  final String itemName;
  final String itemDescription;
  final String? itemImage; // รูปประกอบสถานะ [1] รอไรเดอร์มารับสินค้า
  final String? pickupImage; // รูปประกอบสถานะ [3] ไรเดอร์รับสินค้าแล้ว
  final String? deliveryImage; // รูปประกอบสถานะ [4] ไรเดอร์นำส่งสินค้าแล้ว
  final DeliveryStatus status;
  final String? riderId;
  final DateTime createdAt;
  final DateTime? updatedAt;

  Delivery({
    required this.id,
    required this.senderId,
    required this.receiverPhoneNumber,
    required this.pickupAddress,
    required this.deliveryAddress,
    required this.itemName,
    required this.itemDescription,
    this.itemImage,
    this.pickupImage,
    this.deliveryImage,
    required this.status,
    this.riderId,
    required this.createdAt,
    this.updatedAt,
  });

  // Convert Delivery to Map for database storage
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'senderId': senderId,
      'receiverPhoneNumber': receiverPhoneNumber,
      'pickupAddress': pickupAddress.toMap(),
      'deliveryAddress': deliveryAddress.toMap(),
      'itemName': itemName,
      'itemDescription': itemDescription,
      'itemImage': itemImage,
      'pickupImage': pickupImage,
      'deliveryImage': deliveryImage,
      'status': status.index,
      'riderId': riderId,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'updatedAt': updatedAt?.millisecondsSinceEpoch,
    };
  }

  // Create Delivery from Map
  factory Delivery.fromMap(Map<String, dynamic> map) {
    return Delivery(
      id: map['id'],
      senderId: map['senderId'],
      receiverPhoneNumber: map['receiverPhoneNumber'],
      pickupAddress: Address.fromMap(map['pickupAddress']),
      deliveryAddress: Address.fromMap(map['deliveryAddress']),
      itemName: map['itemName'],
      itemDescription: map['itemDescription'],
      itemImage: map['itemImage'],
      pickupImage: map['pickupImage'],
      deliveryImage: map['deliveryImage'],
      status: _mapStatusFromApi(map['status']),
      riderId: map['riderId'],
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['createdAt']),
      updatedAt: map['updatedAt'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['updatedAt'])
          : null,
    );
  }

  // Helper method to map API status to enum
  static DeliveryStatus _mapStatusFromApi(int apiStatus) {
    switch (apiStatus) {
      case 1:
        return DeliveryStatus.waitingForRider;
      case 2:
        return DeliveryStatus.riderAccepted;
      case 3:
        return DeliveryStatus.riderPickedUp;
      case 4:
        return DeliveryStatus.delivered;
      default:
        return DeliveryStatus.waitingForRider;
    }
  }

  // Get status description in Thai
  String getStatusDescription() {
    switch (status) {
      case DeliveryStatus.waitingForRider:
        return 'รอไรเดอร์รับงาน';
      case DeliveryStatus.riderAccepted:
        return 'ไรเดอร์รับงานแล้ว';
      case DeliveryStatus.riderPickedUp:
        return 'กำลังเดินทางส่ง';
      case DeliveryStatus.delivered:
        return 'ส่งสำเร็จแล้ว';
      default:
        return 'สถานะไม่ทราบ';
    }
  }

  // Update delivery status
  Delivery copyWith({
    DeliveryStatus? status,
    String? riderId,
    String? pickupImage,
    String? deliveryImage,
    DateTime? updatedAt,
  }) {
    return Delivery(
      id: id,
      senderId: senderId,
      receiverPhoneNumber: receiverPhoneNumber,
      pickupAddress: pickupAddress,
      deliveryAddress: deliveryAddress,
      itemName: itemName,
      itemDescription: itemDescription,
      itemImage: itemImage,
      pickupImage: pickupImage ?? this.pickupImage,
      deliveryImage: deliveryImage ?? this.deliveryImage,
      status: status ?? this.status,
      riderId: riderId ?? this.riderId,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}