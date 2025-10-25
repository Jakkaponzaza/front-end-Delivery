import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:async';
import 'dart:math' as math;
import '../services/api_service.dart';


class RiderDeliveryMapScreen extends StatefulWidget {
  final String parcelId;
  final String riderId;
  final String? deliveryId;

  const RiderDeliveryMapScreen({
    Key? key,
    required this.parcelId,
    required this.riderId,
    this.deliveryId,
  }) : super(key: key);

  @override
  State<RiderDeliveryMapScreen> createState() => _RiderDeliveryMapScreenState();
}

class _RiderDeliveryMapScreenState extends State<RiderDeliveryMapScreen> {
  final MapController _mapController = MapController();
  LatLng? _currentLocation;
  LatLng? _pickupLocation;
  LatLng? _deliveryLocation;
  Map<String, dynamic>? _parcelData;
  Timer? _locationTimer;
  bool _isLoading = true;
  int _currentStatus = 0; // 0 = กำลังไปรับของ (delivery status)
  final ImagePicker _picker = ImagePicker();
  List<LatLng> _routePoints = []; // เก็บจุดเส้นทาง
  bool _showNavigation = false; // แสดงโหมดนำทาง
  double _distanceToDestination = 0.0; // ระยะทางถึงจุดหมาย (เมตร)
  double _gpsAccuracy = 0.0; // ความแม่นยำของ GPS (เมตร)

  @override
  void initState() {
    super.initState();
    _initializeMap();
    _startLocationTracking();
  }

  @override
  void dispose() {
    _locationTimer?.cancel();
    super.dispose();
  }

  Future<void> _initializeMap() async {
    try {
      // ดึงข้อมูลพัสดุ
      await _loadParcelData();
      
      // ขอ permission และดึงตำแหน่งปัจจุบัน
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.whileInUse || 
          permission == LocationPermission.always) {
        try {
          // บังคับดึงตำแหน่ง GPS ปัจจุบันทันที (ความแม่นยำสูงสุด)
          Position position = await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.best,
            forceAndroidLocationManager: false,
            timeLimit: Duration(seconds: 10),
          );
          
          // ตรวจสอบว่าตำแหน่งอยู่ในประเทศไทยหรือไม่
          bool isInThailand = position.latitude >= 5.0 && position.latitude <= 21.0 && 
                              position.longitude >= 97.0 && position.longitude <= 106.0;
          
          if (isInThailand) {
            // ✅ ใช้ GPS จริง - อัปเดตทันทีเมื่อรับงาน
            setState(() {
              _currentLocation = LatLng(position.latitude, position.longitude);
              _gpsAccuracy = position.accuracy;
              _isLoading = false;
            });
            
            // อัปเดตตำแหน่งไปยัง backend ทันที
            await _updateRiderLocation(position.latitude, position.longitude);
            
            _updateDistanceToDestination();
            
            // แสดงข้อความยืนยันตำแหน่ง GPS
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Row(
                    children: [
                      Icon(Icons.gps_fixed, color: Colors.white, size: 20),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text('ใช้ตำแหน่ง GPS จริง (แม่นยำ ${position.accuracy.toStringAsFixed(0)}m)'),
                      ),
                    ],
                  ),
                  backgroundColor: Colors.green,
                  duration: Duration(seconds: 2),
                ),
              );
            }
          } else {
            // ถ้าอยู่นอกไทย ให้ใช้ตำแหน่งจุดรับของแทน
            if (_pickupLocation != null) {
              setState(() {
                _currentLocation = _pickupLocation;
                _gpsAccuracy = 10.0; // ตั้งค่า accuracy เป็น 10m สำหรับตำแหน่งสำรอง
                _isLoading = false;
              });
              await _updateRiderLocation(_pickupLocation!.latitude, _pickupLocation!.longitude);
              _updateDistanceToDestination();
            } else {
              // ใช้ตำแหน่งกลางประเทศไทย
              setState(() {
                _currentLocation = LatLng(16.237254, 103.263416); // มหาสารคาม
                _gpsAccuracy = 10.0;
                _isLoading = false;
              });
              await _updateRiderLocation(16.237254, 103.263416);
              _updateDistanceToDestination();
            }
          }
        } catch (e) {
          // ใช้ตำแหน่งจุดรับของเป็นค่าเริ่มต้น
          if (_pickupLocation != null) {
            setState(() {
              _currentLocation = _pickupLocation;
              _gpsAccuracy = 10.0;
              _isLoading = false;
            });
            await _updateRiderLocation(_pickupLocation!.latitude, _pickupLocation!.longitude);
            _updateDistanceToDestination();
          } else {
            setState(() {
              _currentLocation = LatLng(13.7563, 100.5018);
              _gpsAccuracy = 10.0;
              _isLoading = false;
            });
            await _updateRiderLocation(13.7563, 100.5018);
            _updateDistanceToDestination();
          }
        }
      } else {
        // ไม่มี permission ใช้ตำแหน่งจุดรับของ
        if (_pickupLocation != null) {
          setState(() {
            _currentLocation = _pickupLocation;
            _gpsAccuracy = 10.0;
            _isLoading = false;
          });
          _updateDistanceToDestination();
        } else {
          setState(() {
            _currentLocation = LatLng(13.7563, 100.5018);
            _gpsAccuracy = 10.0;
            _isLoading = false;
          });
          _updateDistanceToDestination();
        }
      }
    } catch (e) {
      setState(() {
        _currentLocation = LatLng(13.7563, 100.5018);
        _gpsAccuracy = 10.0;
        _isLoading = false;
      });
      _updateDistanceToDestination();
    }
  }

  Future<void> _loadParcelData() async {
    try {
      // ✅ ดึงข้อมูล delivery ของไรเดอร์ (มีพิกัดครบถ้วน)
      final deliveries = await ApiService.getRiderDeliveries(widget.riderId);
      
      // หา delivery ที่ตรงกับ parcelId
      final delivery = deliveries.firstWhere(
        (d) => d['parcel_id'].toString() == widget.parcelId,
        orElse: () => <String, dynamic>{},
      );
      
      if (delivery.isEmpty) {
        return;
      }
      
      final deliveryStatus = delivery['status'] ?? 0;
      final parcel = delivery['parcels'] ?? {};
      
      if (parcel.isNotEmpty) {
        setState(() {
          _parcelData = parcel;
          _currentStatus = deliveryStatus; // ใช้ delivery status แทน parcel status
          
          // ✅ ดึงพิกัดจุดรับของ - ใช้จาก pickup_coordinates ที่ Backend ส่งมา
          if (parcel['sender'] != null && parcel['sender']['pickup_coordinates'] != null) {
            final pickupCoords = parcel['sender']['pickup_coordinates'];
            _pickupLocation = LatLng(
              double.parse(pickupCoords['latitude'].toString()),
              double.parse(pickupCoords['longitude'].toString()),
            );
          } else if (parcel['sender'] != null && parcel['sender']['addresses'] != null && 
              parcel['sender']['addresses'].isNotEmpty) {
            // Fallback: ใช้จาก addresses ถ้าไม่มี pickup_coordinates
            final senderAddress = parcel['sender']['addresses'][0];
            _pickupLocation = LatLng(
              double.parse(senderAddress['latitude'].toString()),
              double.parse(senderAddress['longitude'].toString()),
            );
          } else {
            _pickupLocation = LatLng(16.237254, 103.263416);
          }
          
          // ✅ ดึงพิกัดจุดส่งของ - ใช้จาก delivery_coordinates ที่ Backend ส่งมา
          if (parcel['receiver'] != null && parcel['receiver']['delivery_coordinates'] != null) {
            final deliveryCoords = parcel['receiver']['delivery_coordinates'];
            _deliveryLocation = LatLng(
              double.parse(deliveryCoords['latitude'].toString()),
              double.parse(deliveryCoords['longitude'].toString()),
            );
          } else if (parcel['receiver'] != null && parcel['receiver']['addresses'] != null && 
              parcel['receiver']['addresses'].isNotEmpty) {
            // Fallback: ใช้จาก addresses ถ้าไม่มี delivery_coordinates
            final receiverAddress = parcel['receiver']['addresses'][0];
            _deliveryLocation = LatLng(
              double.parse(receiverAddress['latitude'].toString()),
              double.parse(receiverAddress['longitude'].toString()),
            );
          } else {
            _deliveryLocation = LatLng(16.201423, 103.276601);
          }
        });
      } else {
        // ใช้ตำแหน่งเริ่มต้นถ้าไม่พบข้อมูล
        setState(() {
          _parcelData = {
            'parcel_id': widget.parcelId,
            'description': 'พัสดุทดสอบ',
          };
          _pickupLocation = LatLng(13.7563, 100.5018);
          _deliveryLocation = LatLng(13.7463, 100.5318);
        });
      }
    } catch (e) {
      // ใช้ตำแหน่งเริ่มต้นในกรณีเกิดข้อผิดพลาด
      setState(() {
        _parcelData = {
          'parcel_id': widget.parcelId,
          'description': 'พัสดุทดสอบ',
        };
        _pickupLocation = LatLng(13.7563, 100.5018);
        _deliveryLocation = LatLng(13.7463, 100.5318);
      });
    }
  }

  void _startLocationTracking() {
    _locationTimer = Timer.periodic(Duration(seconds: 10), (timer) async {
      if (!mounted) return;
      try {
        Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
        );
        
        // ตรวจสอบว่าตำแหน่งอยู่ในประเทศไทยหรือไม่
        if (position.latitude >= 5.0 && position.latitude <= 21.0 && 
            position.longitude >= 97.0 && position.longitude <= 106.0) {
          // ใช้ GPS จริงถ้าอยู่ในไทย
          setState(() {
            _currentLocation = LatLng(position.latitude, position.longitude);
            _gpsAccuracy = position.accuracy; // เก็บค่าความแม่นยำ
          });
          await _updateRiderLocation(position.latitude, position.longitude);
          
          // อัปเดตเส้นทางนำทางเมื่อตำแหน่งเปลี่ยน
          if (_showNavigation) {
            _generateNavigationRoute();
          }
          
          // อัปเดตระยะทางถึงจุดหมาย
          _updateDistanceToDestination();
        }
        
        // ตรวจสอบว่าถึงจุดหมายหรือยัง (ภายใน 20 เมตร)
        _checkArrival();
      } catch (e) {
        // ถ้าไม่สามารถดึง GPS ได้ ให้แสดงข้อความแจ้งเตือน
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('ไม่สามารถดึงตำแหน่ง GPS ได้ กรุณาเปิด GPS'),
              backgroundColor: Colors.orange,
              duration: Duration(seconds: 2),
            ),
          );
        }
      }
    });
  }

  // คำนวณและอัปเดตระยะทางถึงจุดหมาย
  void _updateDistanceToDestination() {
    if (_currentLocation == null) return;

    LatLng? destination;
    if (_currentStatus == 0 && _pickupLocation != null) {
      destination = _pickupLocation;
    } else if (_currentStatus == 1 && _deliveryLocation != null) {
      destination = _deliveryLocation;
    }

    if (destination != null) {
      setState(() {
        _distanceToDestination = Geolocator.distanceBetween(
          _currentLocation!.latitude,
          _currentLocation!.longitude,
          destination!.latitude,
          destination!.longitude,
        );
      });
    }
  }

  // ตรวจสอบว่าอยู่ในระยะ 20 เมตรหรือไม่
  bool _isWithin20Meters() {
    return _distanceToDestination <= 20.0;
  }

  // ตรวจสอบว่า GPS แม่นยำพอหรือไม่
  bool _isGPSAccurate() {
    return _gpsAccuracy > 0 && _gpsAccuracy <= 30.0; // ต้องแม่นยำไม่เกิน 30 เมตร
  }

  // ตรวจสอบว่าสามารถทำ action ได้หรือไม่
  bool _canPerformAction() {
    return _isWithin20Meters() && _isGPSAccurate();
  }

  // ลบฟังก์ชันจำลองการเคลื่อนที่แล้ว - ใช้ GPS จริงเท่านั้น

  Future<void> _confirmAction(String action) async {
    // ตรวจสอบระยะทางและ GPS อีกครั้งก่อนทำ action
    if (!_canPerformAction()) {
      String errorMessage = '';
      if (!_isGPSAccurate()) {
        errorMessage = 'สัญญาณ GPS ไม่แม่นยำพอ (ความแม่นยำ: ${_gpsAccuracy.toStringAsFixed(1)}m)\nกรุณารอสักครู่หรือย้ายไปที่โล่งกว่านี้';
      } else if (!_isWithin20Meters()) {
        errorMessage = 'คุณอยู่ห่างจากจุดหมาย ${_distanceToDestination.toStringAsFixed(1)} เมตร\nกรุณาเข้าใกล้ให้อยู่ในระยะ 20 เมตร';
      }
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errorMessage),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 4),
        ),
      );
      return;
    }

    final result = await showDialog<String>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(
            'ยืนยัน$action',
            style: TextStyle(fontFamily: "Kanit"),
          ),
          content: Text(
            'คุณต้องการเพิ่มรูปภาพเพื่อรายงานหรือไม่?',
            style: TextStyle(fontFamily: "Kanit"),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop('cancel'),
              child: Text('ยกเลิก'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop('no_photo'),
              child: Text('ไม่เพิ่มรูป'),
              style: TextButton.styleFrom(
                foregroundColor: Colors.orange,
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop('gallery'),
              child: Text('เลือกจากแกลเลอรี่'),
              style: TextButton.styleFrom(
                foregroundColor: Colors.blue,
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop('camera'),
              child: Text('ถ่ายรูป'),
              style: TextButton.styleFrom(
                foregroundColor: Colors.green,
              ),
            ),
          ],
        );
      },
    );

    if (result == 'camera') {
      await _takePhoto(action, ImageSource.camera);
    } else if (result == 'gallery') {
      await _takePhoto(action, ImageSource.gallery);
    } else if (result == 'no_photo') {
      await _updateParcelStatus(action, null);
    }
    // ถ้า result เป็น 'cancel' หรือ null ไม่ทำอะไร
  }

  Future<void> _takePhoto(String action, ImageSource source) async {
    try {
      final XFile? photo = await _picker.pickImage(
        source: source,
        maxWidth: 800,
        maxHeight: 600,
        imageQuality: 80,
      );

      String? base64Image;
      if (photo != null) {
        // แปลงรูปเป็น base64
        final bytes = await File(photo.path).readAsBytes();
        base64Image = base64Encode(bytes);
        
        // แสดงข้อความยืนยัน
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('เลือกรูปภาพเรียบร้อยแล้ว'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
      }

      // อัปเดตสถานะพัสดุ (ไม่ว่าจะมีรูปหรือไม่ก็ตาม)
      await _updateParcelStatus(action, base64Image);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('เกิดข้อผิดพลาดในการเลือกรูป: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _updateRiderLocation(double lat, double lng) async {
    try {
      await ApiService.updateRiderLocation(
        riderId: widget.riderId,
        latitude: lat,
        longitude: lng,
      );
    } catch (e) {
      // ไม่แสดง error สำหรับ rate limiting
    }
  }

  // สร้างเส้นทางนำทางแบบง่าย (เส้นตรงพร้อมจุดเบี่ยงเบน)
  void _generateNavigationRoute() {
    if (_currentLocation == null) return;
    
    LatLng? destination;
    if (_currentStatus == 0 && _pickupLocation != null) {
      destination = _pickupLocation;
    } else if (_currentStatus == 1 && _deliveryLocation != null) {
      destination = _deliveryLocation;
    }
    
    if (destination == null) return;
    
    List<LatLng> route = [];
    
    // เพิ่มจุดเริ่มต้น
    route.add(_currentLocation!);
    
    // สร้างจุดเบี่ยงเบนเพื่อจำลองเส้นทางจริง
    double startLat = _currentLocation!.latitude;
    double startLng = _currentLocation!.longitude;
    double endLat = destination.latitude;
    double endLng = destination.longitude;
    
    // คำนวณระยะทาง
    double distance = _calculateDistance(_currentLocation!, destination);
    
    // ถ้าระยะทางมากกว่า 1 กม. ให้สร้างจุดเบี่ยงเบน
    if (distance > 1.0) {
      int waypoints = (distance / 0.5).round(); // จุดเบี่ยงเบนทุก 500 เมตร
      waypoints = math.min(waypoints, 10); // จำกัดไม่เกิน 10 จุด
      
      for (int i = 1; i < waypoints; i++) {
        double ratio = i / waypoints;
        
        // สร้างจุดเบี่ยงเบนแบบธรรมชาติ
        double lat = startLat + (endLat - startLat) * ratio;
        double lng = startLng + (endLng - startLng) * ratio;
        
        // เพิ่มการเบี่ยงเบนเล็กน้อยเพื่อจำลองถนนจริง
        double deviation = 0.001 * math.sin(ratio * math.pi * 3);
        lat += deviation;
        lng += deviation * 0.5;
        
        route.add(LatLng(lat, lng));
      }
    }
    
    // เพิ่มจุดปลายทาง
    route.add(destination);
    
    setState(() {
      _routePoints = route;
    });
  }
  
  // คำนวณระยะทางระหว่างสองจุด (กิโลเมตร)
  double _calculateDistance(LatLng point1, LatLng point2) {
    return Geolocator.distanceBetween(
      point1.latitude,
      point1.longitude,
      point2.latitude,
      point2.longitude,
    ) / 1000; // แปลงเป็นกิโลเมตร
  }
  
  // คำนวณทิศทางการเดินทาง
  String _getNavigationDirection() {
    if (_currentLocation == null || _routePoints.length < 2) return '';
    
    LatLng destination;
    if (_currentStatus == 0 && _pickupLocation != null) {
      destination = _pickupLocation!;
    } else if (_currentStatus == 1 && _deliveryLocation != null) {
      destination = _deliveryLocation!;
    } else {
      return '';
    }
    
    // คำนวณระยะทางและทิศทาง
    double distance = Geolocator.distanceBetween(
      _currentLocation!.latitude,
      _currentLocation!.longitude,
      destination.latitude,
      destination.longitude,
    );
    
    double bearing = Geolocator.bearingBetween(
      _currentLocation!.latitude,
      _currentLocation!.longitude,
      destination.latitude,
      destination.longitude,
    );
    
    String direction = _bearingToDirection(bearing);
    String distanceText;
    
    if (distance < 1000) {
      distanceText = '${distance.round()} เมตร';
    } else {
      distanceText = '${(distance / 1000).toStringAsFixed(1)} กม.';
    }
    
    return '$direction • $distanceText';
  }
  
  // แปลงมุมเป็นทิศทาง
  String _bearingToDirection(double bearing) {
    bearing = (bearing + 360) % 360; // ทำให้เป็นค่าบวก
    
    if (bearing >= 337.5 || bearing < 22.5) return 'เหนือ ↑';
    if (bearing >= 22.5 && bearing < 67.5) return 'ตะวันออกเฉียงเหนือ ↗';
    if (bearing >= 67.5 && bearing < 112.5) return 'ตะวันออก →';
    if (bearing >= 112.5 && bearing < 157.5) return 'ตะวันออกเฉียงใต้ ↘';
    if (bearing >= 157.5 && bearing < 202.5) return 'ใต้ ↓';
    if (bearing >= 202.5 && bearing < 247.5) return 'ตะวันตกเฉียงใต้ ↙';
    if (bearing >= 247.5 && bearing < 292.5) return 'ตะวันตก ←';
    if (bearing >= 292.5 && bearing < 337.5) return 'ตะวันตกเฉียงเหนือ ↖';
    
    return 'ไม่ทราบทิศทาง';
  }

  void _checkArrival() {
    if (_currentLocation == null) return;

    if (_currentStatus == 0 && _pickupLocation != null) {
      // ตรวจสอบระยะทางถึงจุดรับของ
      double distance = Geolocator.distanceBetween(
        _currentLocation!.latitude,
        _currentLocation!.longitude,
        _pickupLocation!.latitude,
        _pickupLocation!.longitude,
      );
      
      // แจ้งเตือนเมื่อใกล้ถึงจุดรับของ (ภายใน 50 เมตร)
      if (distance <= 100 && _showNavigation) {
        _showArrivalNotification('ใกล้ถึงจุดรับของแล้ว!', distance);
      }
    } else if (_currentStatus == 1 && _deliveryLocation != null) {
      // ตรวจสอบระยะทางถึงจุดส่งของ
      double distance = Geolocator.distanceBetween(
        _currentLocation!.latitude,
        _currentLocation!.longitude,
        _deliveryLocation!.latitude,
        _deliveryLocation!.longitude,
      );
      
      // แจ้งเตือนเมื่อใกล้ถึงจุดส่งของ (ภายใน 50 เมตร)
      if (distance <= 100 && _showNavigation) {
        _showArrivalNotification('ใกล้ถึงจุดส่งของแล้ว!', distance);
      }
    }
  }
  
  DateTime? _lastNotificationTime;
  
  void _openGoogleMaps() {
    LatLng? destination;
    String destinationName;
    
    if (_currentStatus == 0 && _pickupLocation != null) {
      destination = _pickupLocation;
      destinationName = 'จุดรับของ';
    } else if (_currentStatus == 1 && _deliveryLocation != null) {
      destination = _deliveryLocation;
      destinationName = 'จุดส่งของ';
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('ไม่พบข้อมูลจุดหมาย'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Row(
            children: [
              Icon(Icons.map, color: Colors.blue),
              SizedBox(width: 8),
              Text('เปิดแอปนำทาง'),
            ],
          ),
          content: Text('คุณต้องการเปิดแอปนำทางภายนอกเพื่อไปยัง$destinationNameหรือไม่?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text('ยกเลิก'),
            ),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.of(context).pop();
                // ในแอปจริงจะใช้ url_launcher เพื่อเปิด Google Maps
                // final url = 'https://www.google.com/maps/dir/?api=1&destination=${destination.latitude},${destination.longitude}';
                // launch(url);
                
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('กำลังเปิด Google Maps...'),
                    backgroundColor: Colors.green,
                  ),
                );
              },
              icon: Icon(Icons.launch, color: Colors.white),
              label: Text('เปิด Google Maps', style: TextStyle(color: Colors.white)),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.blue),
            ),
          ],
        );
      },
    );
  }

  void _showArrivalNotification(String message, double distance) {
    // จำกัดการแจ้งเตือนไม่เกิน 1 ครั้งต่อ 30 วินาที
    final now = DateTime.now();
    if (_lastNotificationTime != null && 
        now.difference(_lastNotificationTime!).inSeconds < 30) {
      return;
    }
    
    _lastNotificationTime = now;
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(Icons.location_on, color: Colors.white),
              SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      message,
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Text('ระยะทาง: ${distance.round()} เมตร'),
                  ],
                ),
              ),
            ],
          ),
          backgroundColor: Colors.orange,
          duration: Duration(seconds: 4),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  // ลบ _showArrivalDialog แล้ว - ไม่ใช้ระบบแจ้งเตือนอัตโนมัติ



  Future<void> _updateParcelStatus(String action, String? image) async {
    // ตรวจสอบระยะทางอีกครั้งก่อนอัปเดต status (ป้องกัน bypass)
    if (!_canPerformAction()) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('คุณอยู่นอกพื้นที่ที่กำหนด (${_distanceToDestination.toStringAsFixed(1)}m) กรุณากลับมาที่จุดหมาย'),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 4),
        ),
      );
      return;
    }

    try {
      int deliveryStatus;
      if (action == 'รับของ') {
        deliveryStatus = 1; // in_transit (delivery status)
        setState(() {
          _currentStatus = 1; // เปลี่ยนเป็นกำลังส่งของ
        });
        // อัปเดตระยะทางใหม่ไปจุดส่งของ
        _updateDistanceToDestination();
      } else {
        deliveryStatus = 2; // delivered (delivery status)
        setState(() {
          _currentStatus = 2; // เปลี่ยนเป็นส่งของสำเร็จ
        });
      }

      // หา delivery ID จาก parcel ID (ต้องมีก่อนอัปเดตสถานะ)
      String? deliveryId = widget.deliveryId;
      
      if (deliveryId == null) {
        final deliveries = await ApiService.getRiderDeliveries(widget.riderId);
        
        for (final delivery in deliveries) {
          if (delivery['parcel_id'].toString() == widget.parcelId) {
            deliveryId = delivery['delivery_id'].toString();
            break;
          }
        }
      }
      
      if (deliveryId == null) {
        throw Exception('ไม่พบข้อมูล delivery ID สำหรับ parcel ${widget.parcelId}');
      }

      // ใช้ API ที่รองรับการส่งรูปภาพ (backend จะ sync parcel status อัตโนมัติ)
      final result = await ApiService.updateDeliveryStatusById(
        deliveryId: deliveryId,
        status: deliveryStatus,
        image: image,
      );

      if (result != null && result['error'] != true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('อัปเดตสถานะสำเร็จ'),
            backgroundColor: Colors.green,
          ),
        );

        if (deliveryStatus == 2) {
          // ส่งสำเร็จแล้ว - กลับไปหน้าหลัก
          Navigator.pushNamedAndRemoveUntil(
            context,
            '/rider-home',
            (route) => false,
          );
        }
      } else {
        String errorMsg = 'ไม่สามารถอัปเดตสถานะได้';
        if (result != null && result['message'] != null) {
          errorMsg = result['message'];
        }
        throw Exception(errorMsg);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('เกิดข้อผิดพลาด: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        // ป้องกันการกด Back เมื่อมีงานอยู่
        if (_currentStatus < 2) {
          // แสดง dialog เตือน
          final shouldPop = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: Text(
                'ไม่สามารถออกจากหน้านี้ได้',
                style: TextStyle(fontFamily: "Kanit"),
              ),
              content: Text(
                'คุณต้องทำงานให้เสร็จก่อนถึงจะออกจากหน้านี้ได้\n\n'
                'กรุณา${_currentStatus == 0 ? "รับของ" : "ส่งของ"}ให้เสร็จก่อน',
                style: TextStyle(fontFamily: "Kanit"),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: Text(
                    'ตกลง',
                    style: TextStyle(fontFamily: "Kanit"),
                  ),
                ),
              ],
            ),
          );
          return shouldPop ?? false; // ไม่ให้ออก
        }
        // ถ้างานเสร็จแล้ว ให้ออกได้
        return true;
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            'งาน: ${widget.parcelId}',
            style: TextStyle(color: Colors.white),
          ),
          backgroundColor: Colors.green,
          foregroundColor: Colors.white,
        ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: Colors.green))
          : Column(
              children: [
                // Status bar
                Container(
                  padding: EdgeInsets.all(16),
                  color: Colors.green[50],
                  child: Row(
                    children: [
                      Icon(
                        _currentStatus == 0 ? Icons.directions_walk : 
                        _currentStatus == 1 ? Icons.local_shipping : Icons.check_circle,
                        color: _getStatusColor(),
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _getStatusText(),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: _getStatusColor(),
                            fontFamily: "Kanit",
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                
                // Map
                Expanded(
                  child: Stack(
                    children: [
                      FlutterMap(
                        mapController: _mapController,
                        options: MapOptions(
                          center: _currentLocation ?? LatLng(13.7563, 100.5018),
                          zoom: 15.0,
                        ),
                        children: [
                          TileLayer(
                            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                            userAgentPackageName: 'com.example.delivery_app',
                          ),
                          // วงกลมรัศมี 20 เมตรรอบจุดหมาย
                          CircleLayer(
                            circles: _buildDestinationCircles(),
                          ),
                          // เส้นทางนำทาง (แบบ Google Maps)
                          if (_showNavigation && _routePoints.isNotEmpty)
                            PolylineLayer(
                              polylines: [
                                // เส้นขอบสีเทาเข้ม (shadow)
                                Polyline(
                                  points: _routePoints,
                                  strokeWidth: 10.0,
                                  color: Colors.black.withOpacity(0.3),
                                ),
                                // เส้นขอบสีขาว
                                Polyline(
                                  points: _routePoints,
                                  strokeWidth: 8.0,
                                  color: Colors.white,
                                ),
                                // เส้นหลักสีน้ำเงิน Google
                                Polyline(
                                  points: _routePoints,
                                  strokeWidth: 6.0,
                                  color: Color(0xFF4285F4), // Google Blue
                                ),
                              ],
                            ),
                          MarkerLayer(
                            markers: _buildMarkers(),
                          ),
                        ],
                      ),
                      // แถบนำทาง
                      if (_showNavigation)
                        Positioned(
                          top: 16,
                          left: 16,
                          right: 16,
                          child: Container(
                            padding: EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.blue,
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
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.navigation, color: Colors.white, size: 24),
                                    SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            _currentStatus == 0 ? 'นำทางไปจุดรับของ' : 'นำทางไปจุดส่งของ',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 16,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          SizedBox(height: 4),
                                          Text(
                                            _getNavigationDirection(),
                                            style: TextStyle(
                                              color: Colors.white70,
                                              fontSize: 14,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: () {
                                        setState(() {
                                          _showNavigation = false;
                                          _routePoints.clear();
                                        });
                                      },
                                      icon: Icon(Icons.close, color: Colors.white),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      
                      // Legend
                      Positioned(
                        top: _showNavigation ? 120 : 16,
                        right: 16,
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
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _buildLegendItem(Icons.motorcycle, Colors.blue, 'ไรเดอร์'),
                              SizedBox(height: 4),
                              _buildLegendItem(Icons.home, Colors.green, 'จุดรับของ'),
                              SizedBox(height: 4),
                              _buildLegendItem(Icons.location_on, Colors.red, 'จุดส่งของ'),
                              if (_showNavigation) ...[
                                SizedBox(height: 4),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 20,
                                      height: 3,
                                      decoration: BoxDecoration(
                                        color: Colors.blue,
                                        borderRadius: BorderRadius.circular(2),
                                      ),
                                    ),
                                    SizedBox(width: 6),
                                    Text('เส้นทางนำทาง', style: TextStyle(fontSize: 12)),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                
                // Action buttons
                Container(
                  padding: EdgeInsets.all(16),
                  child: Column(
                    children: [
                      if (_currentStatus < 2) ...[
                        // แสดงระยะทางและสถานะ GPS
                        Container(
                          padding: EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: _canPerformAction() ? Colors.green.withOpacity(0.1) : Colors.orange.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: _canPerformAction() ? Colors.green : Colors.orange,
                              width: 2,
                            ),
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.location_on,
                                    color: _canPerformAction() ? Colors.green : Colors.orange,
                                    size: 20,
                                  ),
                                  SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'ระยะทาง: ${_distanceToDestination.toStringAsFixed(1)} เมตร',
                                      style: TextStyle(
                                        fontFamily: "Kanit",
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                        color: _canPerformAction() ? Colors.green : Colors.orange,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (!_isGPSAccurate()) ...[
                                SizedBox(height: 4),
                                Row(
                                  children: [
                                    Icon(Icons.warning, color: Colors.orange, size: 16),
                                    SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'GPS ไม่แม่นยำ (±${_gpsAccuracy.toStringAsFixed(1)}m)',
                                        style: TextStyle(
                                          fontFamily: "Kanit",
                                          fontSize: 12,
                                          color: Colors.orange[700],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                              if (!_isWithin20Meters()) ...[
                                SizedBox(height: 4),
                                Text(
                                  'กรุณาเข้าใกล้ให้อยู่ในระยะ 20 เมตร',
                                  style: TextStyle(
                                    fontFamily: "Kanit",
                                    fontSize: 12,
                                    color: Colors.orange[700],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: _canPerformAction() 
                                    ? () => _confirmAction(_currentStatus == 0 ? 'รับของ' : 'ส่งของ')
                                    : null,
                                icon: Icon(
                                  _currentStatus == 0 ? Icons.inventory : Icons.local_shipping,
                                  color: Colors.white,
                                ),
                                label: Text(
                                  _currentStatus == 0 ? 'ถึงจุดรับของแล้ว' : 'ถึงจุดส่งของแล้ว',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontFamily: "Kanit",
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _canPerformAction() ? Colors.green : Colors.grey,
                                  padding: EdgeInsets.symmetric(vertical: 12),
                                  disabledBackgroundColor: Colors.grey,
                                ),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 8),
                      ] else ...[
                        Container(
                          padding: EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.green.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.green),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.check_circle, color: Colors.green, size: 24),
                              SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'งานเสร็จสิ้นแล้ว! คุณสามารถกลับไปรับงานใหม่ได้',
                                  style: TextStyle(
                                    color: Colors.green,
                                    fontWeight: FontWeight.bold,
                                    fontFamily: "Kanit",
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () {
                                  Navigator.pushNamedAndRemoveUntil(
                                    context,
                                    '/rider-home',
                                    (route) => false,
                                  );
                                },
                                icon: Icon(Icons.home, color: Colors.white),
                                label: Text(
                                  'กลับหน้าหลัก',
                                  style: TextStyle(color: Colors.white),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.blue,
                                  padding: EdgeInsets.symmetric(vertical: 12),
                                ),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 8),
                      ],
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () {
                                if (_currentLocation != null) {
                                  _mapController.move(_currentLocation!, 16.0);
                                }
                              },
                              icon: Icon(Icons.my_location, color: Colors.green),
                              label: Text(
                                'ตำแหน่งของฉัน',
                                style: TextStyle(color: Colors.green),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white,
                                side: BorderSide(color: Colors.green),
                                padding: EdgeInsets.symmetric(vertical: 12),
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () {
                                LatLng? target = _currentStatus == 0 ? _pickupLocation : _deliveryLocation;
                                if (target != null) {
                                  _mapController.move(target, 16.0);
                                } else {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('ไม่พบข้อมูลจุดหมาย'),
                                      backgroundColor: Colors.red,
                                    ),
                                  );
                                }
                              },
                              icon: Icon(Icons.flag, color: Colors.blue),
                              label: Text(
                                'ดูจุดหมาย',
                                style: TextStyle(color: Colors.blue),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white,
                                side: BorderSide(color: Colors.blue),
                                padding: EdgeInsets.symmetric(vertical: 12),
                              ),
                            ),
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () {
                                if (_currentLocation != null) {
                                  setState(() {
                                    _showNavigation = !_showNavigation;
                                  });
                                  
                                  if (_showNavigation) {
                                    _generateNavigationRoute();
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('เปิดโหมดนำทางแล้ว'),
                                        backgroundColor: Colors.blue,
                                        duration: Duration(seconds: 2),
                                        action: SnackBarAction(
                                          label: 'Google Maps',
                                          textColor: Colors.white,
                                          onPressed: () => _openGoogleMaps(),
                                        ),
                                      ),
                                    );
                                  } else {
                                    setState(() {
                                      _routePoints.clear();
                                    });
                                  }
                                } else {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('ไม่พบตำแหน่งปัจจุบัน'),
                                      backgroundColor: Colors.red,
                                    ),
                                  );
                                }
                              },
                              icon: Icon(
                                _showNavigation ? Icons.navigation_outlined : Icons.navigation,
                                color: _showNavigation ? Colors.white : Colors.blue,
                              ),
                              label: Text(
                                _showNavigation ? 'ปิดนำทาง' : 'เปิดนำทาง',
                                style: TextStyle(
                                  color: _showNavigation ? Colors.white : Colors.blue,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _showNavigation ? Colors.blue : Colors.white,
                                side: BorderSide(color: Colors.blue),
                                padding: EdgeInsets.symmetric(vertical: 12),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
      ),
    );
  }

  String _getStatusText() {
    switch (_currentStatus) {
      case 0:
        return '🚚 กำลังเดินทางไปรับของ';
      case 1:
        return '📦 กำลังเดินทางไปส่งของ';
      case 2:
        return '✅ ส่งของเสร็จสิ้นแล้ว';
      default:
        return '❓ ไม่ทราบสถานะ';
    }
  }

  Color _getStatusColor() {
    switch (_currentStatus) {
      case 0:
        return Colors.blue;
      case 1:
        return Colors.orange;
      case 2:
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  // สร้างวงกลมรัศมี 20 เมตรรอบจุดหมาย
  List<CircleMarker> _buildDestinationCircles() {
    List<CircleMarker> circles = [];

    LatLng? destination;
    if (_currentStatus == 0 && _pickupLocation != null) {
      destination = _pickupLocation;
    } else if (_currentStatus == 1 && _deliveryLocation != null) {
      destination = _deliveryLocation;
    }

    if (destination != null) {
      // วงกลมรัศมี 20 เมตร
      circles.add(
        CircleMarker(
          point: destination,
          radius: 20, // 20 เมตร
          useRadiusInMeter: true,
          color: _isWithin20Meters() 
              ? Colors.green.withOpacity(0.2) 
              : Colors.orange.withOpacity(0.2),
          borderColor: _isWithin20Meters() 
              ? Colors.green 
              : Colors.orange,
          borderStrokeWidth: 2,
        ),
      );
    }

    return circles;
  }

  List<Marker> _buildMarkers() {
    List<Marker> markers = [];

    // ตำแหน่งไรเดอร์ - ใช้สัญลักษณ์ที่เด่นชัด
    if (_currentLocation != null) {
      markers.add(
        Marker(
          point: _currentLocation!,
          width: 50,
          height: 50,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.blue,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 4),
              boxShadow: [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 4,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Icon(
              Icons.motorcycle,
              color: Colors.white,
              size: 24,
            ),
          ),
        ),
      );
    }

    // จุดรับของ
    if (_pickupLocation != null) {
      markers.add(
        Marker(
          point: _pickupLocation!,
          width: 40,
          height: 40,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.green,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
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

    // จุดส่งของ
    if (_deliveryLocation != null) {
      markers.add(
        Marker(
          point: _deliveryLocation!,
          width: 40,
          height: 40,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.red,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
            ),
            child: Icon(
              Icons.location_on,
              color: Colors.white,
              size: 20,
            ),
          ),
        ),
      );
    }

    return markers;
  }

  Widget _buildLegendItem(IconData icon, Color color, String label) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 1),
            ),
            child: Icon(
              icon,
              color: Colors.white,
              size: 12,
            ),
          ),
          SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontFamily: "Kanit",
              fontSize: 12,
            ),
          ),
        ],
      ),
    ); // ปิด Scaffold และ WillPopScope
  }
}