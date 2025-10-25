import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'dart:async';
import 'dart:math' as math;
import '../services/api_service.dart';
import '../models/delivery.dart';

class RiderTrackingScreen extends StatefulWidget {
  final List<Delivery> deliveries;
  final String title;

  const RiderTrackingScreen({
    Key? key,
    required this.deliveries,
    this.title = 'ติดตามไรเดอร์',
  }) : super(key: key);

  @override
  State<RiderTrackingScreen> createState() => _RiderTrackingScreenState();
}

class _RiderTrackingScreenState extends State<RiderTrackingScreen> {
  final MapController _mapController = MapController();
  Map<String, Map<String, dynamic>> _riderLocations = {};
  Timer? _locationUpdateTimer;
  bool _isLoading = true;
  String? _selectedRiderId;

  @override
  void initState() {
    super.initState();
    _loadRiderLocations();
    _startLocationUpdates();
  }

  @override
  void dispose() {
    _locationUpdateTimer?.cancel();
    super.dispose();
  }

  void _startLocationUpdates() {
    // Real-time location updates ทุก 5 วินาที
    _locationUpdateTimer = Timer.periodic(Duration(seconds: 5), (timer) {
      if (mounted) {
        _loadRiderLocations();
      }
    });
  }

  Future<void> _loadRiderLocations() async {
    try {
      // ดึงตำแหน่งไรเดอร์ทั้งหมด
      final allLocations = await ApiService.getAllRiderLocations();
      
      // กรองเฉพาะไรเดอร์ที่กำลังส่งของให้เรา
      final relevantRiderIds = widget.deliveries
          .where((d) => d.riderId != null && 
                       d.riderId!.isNotEmpty && 
                       d.riderId != 'null')
          .map((d) => d.riderId!)
          .toSet();

      final Map<String, Map<String, dynamic>> newLocations = {};
      
      for (final location in allLocations) {
        final riderId = location['rider_id'].toString();
        if (relevantRiderIds.contains(riderId)) {
          newLocations[riderId] = location;
        }
      }
      
      setState(() {
        _riderLocations = newLocations;
        _isLoading = false;
      });
      
      // ปรับแผนที่ให้แสดงไรเดอร์ทั้งหมด
      if (_riderLocations.isNotEmpty) {
        _fitMapToShowAllRiders();
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _fitMapToShowAllRiders() {
    if (_riderLocations.isEmpty) return;

    final points = <LatLng>[];
    
    // เพิ่มตำแหน่งไรเดอร์
    for (final location in _riderLocations.values) {
      if (location['latitude'] != null && location['longitude'] != null) {
        points.add(LatLng(
          location['latitude'].toDouble(),
          location['longitude'].toDouble(),
        ));
      }
    }

    // เพิ่มตำแหน่งปลายทาง
    for (final delivery in widget.deliveries) {
      points.add(LatLng(
        delivery.deliveryAddress.latitude,
        delivery.deliveryAddress.longitude,
      ));
      points.add(LatLng(
        delivery.pickupAddress.latitude,
        delivery.pickupAddress.longitude,
      ));
    }

    if (points.isNotEmpty) {
      final bounds = _calculateBounds(points);
      if (bounds != null) {
        _mapController.fitCamera(
          CameraFit.bounds(
            bounds: bounds,
            padding: EdgeInsets.all(50),
          ),
        );
      }
    }
  }

  LatLngBounds? _calculateBounds(List<LatLng> points) {
    if (points.isEmpty) return null;

    double minLat = points.first.latitude;
    double maxLat = points.first.latitude;
    double minLng = points.first.longitude;
    double maxLng = points.first.longitude;

    for (final point in points) {
      minLat = math.min(minLat, point.latitude);
      maxLat = math.max(maxLat, point.latitude);
      minLng = math.min(minLng, point.longitude);
      maxLng = math.max(maxLng, point.longitude);
    }

    return LatLngBounds(
      LatLng(minLat, minLng),
      LatLng(maxLat, maxLng),
    );
  }

  List<Marker> _buildMarkers() {
    final markers = <Marker>[];

    // Rider markers
    for (final entry in _riderLocations.entries) {
      final riderId = entry.key;
      final location = entry.value;
      
      if (location['latitude'] != null && location['longitude'] != null) {
        final delivery = widget.deliveries.firstWhere(
          (d) => d.riderId == riderId,
          orElse: () => widget.deliveries.first,
        );

        markers.add(
          Marker(
            point: LatLng(
              location['latitude'].toDouble(),
              location['longitude'].toDouble(),
            ),
            width: 50,
            height: 50,
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _selectedRiderId = _selectedRiderId == riderId ? null : riderId;
                });
              },
              child: Container(
                decoration: BoxDecoration(
                  color: _selectedRiderId == riderId ? Colors.orange : Colors.blue,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black26,
                      blurRadius: 4,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.delivery_dining,
                  color: Colors.white,
                  size: 24,
                ),
              ),
            ),
          ),
        );
      }
    }

    // Pickup markers (จุดรับ)
    for (int i = 0; i < widget.deliveries.length; i++) {
      final delivery = widget.deliveries[i];
      
      markers.add(
        Marker(
          point: LatLng(
            delivery.pickupAddress.latitude,
            delivery.pickupAddress.longitude,
          ),
          width: 40,
          height: 40,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.green,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
            ),
            child: Icon(
              Icons.home,
              color: Colors.white,
              size: 20,
            ),
          ),
        ),
      );
    }

    // Destination markers (จุดส่ง) - จัดกลุ่มตามตำแหน่งที่เหมือนกัน
    Map<String, List<Delivery>> groupedDeliveries = {};
    
    // จัดกลุ่มพัสดุตามตำแหน่งปลายทาง
    for (final delivery in widget.deliveries) {
      String locationKey = '${delivery.deliveryAddress.latitude.toStringAsFixed(6)}_${delivery.deliveryAddress.longitude.toStringAsFixed(6)}';
      if (!groupedDeliveries.containsKey(locationKey)) {
        groupedDeliveries[locationKey] = [];
      }
      groupedDeliveries[locationKey]!.add(delivery);
    }

    int groupIndex = 0;
    for (final entry in groupedDeliveries.entries) {
      final deliveriesAtLocation = entry.value;
      final firstDelivery = deliveriesAtLocation.first;
      final colors = [Colors.red, Colors.purple, Colors.orange, Colors.pink, Colors.teal];
      final color = colors[groupIndex % colors.length];

      // ใช้สัญลักษณ์แทนตัวเลข
      IconData icon;
      if (deliveriesAtLocation.length == 1) {
        // ถ้ามีพัสดุเดียว ใช้ไอคอนจุดส่ง
        icon = Icons.location_on;
      } else {
        // ถ้ามีหลายพัสดุ ใช้ไอคอนกลุ่ม
        icon = Icons.location_city;
      }

      markers.add(
        Marker(
          point: LatLng(
            firstDelivery.deliveryAddress.latitude,
            firstDelivery.deliveryAddress.longitude,
          ),
          width: 40,
          height: 40,
          child: GestureDetector(
            onTap: () {
              // แสดงข้อมูลพัสดุทั้งหมดที่ส่งมาที่นี่
              _showDeliveryInfo(deliveriesAtLocation);
            },
            child: Container(
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black26,
                    blurRadius: 4,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Stack(
                children: [
                  Center(
                    child: Icon(
                      icon,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  // แสดงจำนวนพัสดุถ้ามีมากกว่า 1
                  if (deliveriesAtLocation.length > 1)
                    Positioned(
                      top: -2,
                      right: -2,
                      child: Container(
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                          color: Colors.orange,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: Center(
                          child: Text(
                            '${deliveriesAtLocation.length}',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
      groupIndex++;
    }

    return markers;
  }

  void _showDeliveryInfo(List<Delivery> deliveries) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Row(
            children: [
              Icon(Icons.location_on, color: Colors.red),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'จุดส่งของ (${deliveries.length} พัสดุ)',
                  style: TextStyle(fontSize: 18),
                ),
              ),
            ],
          ),
          content: Container(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'ที่อยู่: ${deliveries.first.deliveryAddress.street}',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey[600],
                  ),
                ),
                SizedBox(height: 12),
                Divider(),
                SizedBox(height: 8),
                ...deliveries.map((delivery) => Container(
                  margin: EdgeInsets.only(bottom: 8),
                  padding: EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey[50],
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey[300]!),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.inventory_2, size: 16, color: Colors.blue),
                          SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'พัสดุ: ${delivery.itemName}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Icons.phone, size: 14, color: Colors.grey[600]),
                          SizedBox(width: 6),
                          Text(
                            'ผู้รับ: ${delivery.receiverPhoneNumber}',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(Icons.delivery_dining, size: 14, color: Colors.grey[600]),
                          SizedBox(width: 6),
                          Text(
                            'ไรเดอร์: ${delivery.riderId ?? "ยังไม่มี"}',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                )).toList(),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
              },
              child: Text('ปิด'),
            ),
          ],
        );
      },
    );
  }

  Widget _buildRiderInfo() {
    if (_selectedRiderId == null) return SizedBox.shrink();

    final location = _riderLocations[_selectedRiderId];
    final delivery = widget.deliveries.firstWhere(
      (d) => d.riderId == _selectedRiderId,
      orElse: () => widget.deliveries.first,
    );

    return Positioned(
      bottom: 100,
      left: 16,
      right: 16,
      child: Container(
        padding: EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black26,
              blurRadius: 8,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(Icons.delivery_dining, color: Colors.blue),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'ไรเดอร์: ${location?['rider']?['name'] ?? _selectedRiderId}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.close),
                  onPressed: () {
                    setState(() {
                      _selectedRiderId = null;
                    });
                  },
                ),
              ],
            ),
            SizedBox(height: 8),
            Text(
              'กำลังส่ง: ${delivery.itemName}',
              style: TextStyle(fontSize: 14),
            ),
            Text(
              'ปลายทาง: ${delivery.deliveryAddress.street}',
              style: TextStyle(fontSize: 14, color: Colors.grey[600]),
            ),
            if (location?['updated_at'] != null) ...[
              SizedBox(height: 4),
              Text(
                'อัปเดตล่าสุด: ${_formatTime(location!['updated_at'])}',
                style: TextStyle(fontSize: 12, color: Colors.grey[500]),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _formatTime(String timestamp) {
    try {
      final dateTime = DateTime.parse(timestamp);
      final now = DateTime.now();
      final difference = now.difference(dateTime);
      
      if (difference.inMinutes < 1) {
        return 'เมื่อสักครู่';
      } else if (difference.inMinutes < 60) {
        return '${difference.inMinutes} นาทีที่แล้ว';
      } else {
        return '${difference.inHours} ชั่วโมงที่แล้ว';
      }
    } catch (e) {
      return timestamp;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: Icon(Icons.refresh),
            onPressed: _loadRiderLocations,
          ),
        ],
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: LatLng(13.7563, 100.5018), // Bangkok center
              initialZoom: 12.0,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.delivery_app',
              ),
              MarkerLayer(markers: _buildMarkers()),
            ],
          ),
          
          if (_isLoading)
            Container(
              color: Colors.black26,
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text(
                      'กำลังโหลดตำแหน่งไรเดอร์...',
                      style: TextStyle(color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          
          // แสดงข้อความเมื่อไม่มีไรเดอร์
          if (!_isLoading && _riderLocations.isEmpty && widget.deliveries.isNotEmpty)
            Positioned(
              top: 80,
              left: 16,
              right: 16,
              child: Container(
                padding: EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.orange[100],
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.orange, width: 2),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.info, color: Colors.orange[800]),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'ไม่พบตำแหน่งไรเดอร์',
                            style: TextStyle(
                              color: Colors.orange[800],
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 8),
                    Text(
                      'สาเหตุที่เป็นไปได้:\n• ยังไม่มีไรเดอร์รับงาน\n• ไรเดอร์ยังไม่ได้เปิดแชร์ตำแหน่ง\n• ปัญหาการเชื่อมต่อ',
                      style: TextStyle(
                        color: Colors.orange[700],
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          
          _buildRiderInfo(),
          
          // Legend
          Positioned(
            bottom: 16,
            left: 16,
            child: Container(
              padding: EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black26,
                    blurRadius: 4,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_riderLocations.isNotEmpty) ...[
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.delivery_dining, color: Colors.blue, size: 16),
                        SizedBox(width: 4),
                        Text('ไรเดอร์', style: TextStyle(fontSize: 12)),
                      ],
                    ),
                    SizedBox(height: 4),
                  ],
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.home, color: Colors.green, size: 16),
                      SizedBox(width: 4),
                      Text('จุดรับ', style: TextStyle(fontSize: 12)),
                    ],
                  ),
                  SizedBox(height: 4),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.location_on, color: Colors.red, size: 16),
                          SizedBox(width: 4),
                          Text('จุดส่ง', style: TextStyle(fontSize: 12)),
                        ],
                      ),
                      SizedBox(height: 2),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.location_city, color: Colors.purple, size: 16),
                          SizedBox(width: 4),
                          Text('หลายพัสดุ', style: TextStyle(fontSize: 12)),
                        ],
                      ),
                      SizedBox(height: 2),
                      Text('(กดเพื่อดูรายละเอียด)', style: TextStyle(fontSize: 10, color: Colors.grey[600])),
                    ],
                  ),
                ],
              ),
            ),
          ),
          
          // Real-time indicator
          if (_riderLocations.isNotEmpty)
            Positioned(
              top: 16,
              right: 16,
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.green,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                    ),
                    SizedBox(width: 6),
                    Text(
                      'LIVE',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}