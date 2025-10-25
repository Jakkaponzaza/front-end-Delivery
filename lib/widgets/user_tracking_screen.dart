import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'dart:async';
import 'dart:math';
import '../services/api_service.dart';


class UserTrackingScreen extends StatefulWidget {
  final String parcelId;
  final String? riderId;
  final String? deliveryId;

  const UserTrackingScreen({
    Key? key,
    required this.parcelId,
    this.riderId,
    this.deliveryId,
  }) : super(key: key);

  @override
  State<UserTrackingScreen> createState() => _UserTrackingScreenState();
}

class _UserTrackingScreenState extends State<UserTrackingScreen> {
  final MapController _mapController = MapController();
  LatLng? _riderLocation;
  LatLng? _pickupLocation;
  LatLng? _deliveryLocation;
  Map<String, dynamic>? _parcelData;
  Map<String, dynamic>? _riderData;
  Timer? _trackingTimer;
  bool _isLoading = true;
  int _currentStatus = 2;
  List<LatLng> _riderPath = []; // เก็บประวัติการเคลื่อนไหวของไรเดอร์
  DateTime? _lastUpdateTime;
  bool _hasConnectionError = false;
  int _failedUpdateCount = 0;

  @override
  void initState() {
    super.initState();
    _initializeTracking();
    _startTracking();
  }

  @override
  void dispose() {
    _trackingTimer?.cancel();
    super.dispose();
  }

  Future<void> _initializeTracking() async {
    try {
      // โหลดข้อมูลพัสดุและตำแหน่งไรเดอร์
      await _loadParcelData();
      await _loadRiderLocation();
      
      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _loadParcelData() async {
    try {
      // ใช้ API ที่ให้ข้อมูลครบถ้วน รวมถึงที่อยู่
      // ใช้ user ID ที่ส่งมาหรือหาจากข้อมูลพัสดุ
      String userId = '0';
      
      // ลองหา user ID จากข้อมูลพัสดุก่อน
      final parcels = await ApiService.getParcels();
      final parcel = parcels.firstWhere(
        (p) => p['parcel_id'].toString() == widget.parcelId,
        orElse: () => <String, dynamic>{},
      );
      
      if (parcel.isNotEmpty) {
        // ใช้ sender_id หรือ receiver_id ขึ้นอยู่กับว่าเป็นใคร
        userId = parcel['sender_id']?.toString() ?? parcel['receiver_id']?.toString() ?? '0';
      }
      
      final deliveries = await ApiService.getDeliveriesForUser(userId);
      
      // หาพัสดุที่ตรงกับ parcelId
      final parcelData = deliveries.firstWhere(
        (d) => d['parcel_id'].toString() == widget.parcelId,
        orElse: () => <String, dynamic>{},
      );

      if (parcelData.isNotEmpty) {
        setState(() {
          _parcelData = parcelData;
          _currentStatus = parcelData['status'] ?? 2;

          // ดึงที่อยู่ผู้ส่งและผู้รับ
          final sender = parcelData['sender'];
          final receiver = parcelData['receiver'];
          
          if (sender != null && sender['addresses'] != null && sender['addresses'].isNotEmpty) {
            final senderAddress = sender['addresses'][0];
            if (senderAddress['latitude'] != null && senderAddress['longitude'] != null) {
              _pickupLocation = LatLng(
                double.parse(senderAddress['latitude'].toString()),
                double.parse(senderAddress['longitude'].toString()),
              );
            }
          }

          if (receiver != null && receiver['addresses'] != null && receiver['addresses'].isNotEmpty) {
            final receiverAddress = receiver['addresses'][0];
            if (receiverAddress['latitude'] != null && receiverAddress['longitude'] != null) {
              _deliveryLocation = LatLng(
                double.parse(receiverAddress['latitude'].toString()),
                double.parse(receiverAddress['longitude'].toString()),
              );
            }
          }
        });
      }
    } catch (e) {
      // ไม่ทำอะไร - ให้แสดงหน้าว่างถ้าไม่มีข้อมูล
    }
  }



  Future<void> _loadRiderLocation() async {
    try {
      // ใช้ riderId ที่ส่งมาหรือหาจากพัสดุ
      String? riderId = widget.riderId;
      if (riderId == null && _parcelData != null) {
        riderId = _parcelData!['rider_id']?.toString();
      }
      
      if (riderId == null) {
        setState(() {
          _hasConnectionError = true;
          _failedUpdateCount++;
        });
        return;
      }

      // ดึงตำแหน่งไรเดอร์จาก API
      final riderLocation = await ApiService.getRiderLocation(riderId);
      
      if (riderLocation != null && 
          riderLocation['latitude'] != null && 
          riderLocation['longitude'] != null) {
        final newLocation = LatLng(
          double.parse(riderLocation['latitude'].toString()),
          double.parse(riderLocation['longitude'].toString()),
        );
        
        setState(() {
          // เพิ่มตำแหน่งใหม่ลงในประวัติ
          if (_riderLocation != null && 
              (_riderLocation!.latitude != newLocation.latitude || 
               _riderLocation!.longitude != newLocation.longitude)) {
            _riderPath.add(_riderLocation!);
            // เก็บแค่ 50 จุดล่าสุด
            if (_riderPath.length > 50) {
              _riderPath.removeAt(0);
            }
          }
          _riderLocation = newLocation;
          _lastUpdateTime = DateTime.now();
          _hasConnectionError = false;
          _failedUpdateCount = 0;
        });
      } else {
        setState(() {
          _failedUpdateCount++;
          _hasConnectionError = true;
        });
        // ใช้ตำแหน่งจุดรับของถ้าไม่มีข้อมูลไรเดอร์
        if (_pickupLocation != null && _riderLocation == null) {
          setState(() {
            _riderLocation = _pickupLocation;
          });
        }
      }

      // ดึงข้อมูลไรเดอร์ (ชื่อ, เบอร์โทร)
      final riderInfo = await ApiService.getRiderData(riderId);
      
      if (riderInfo != null) {
        setState(() {
          _riderData = riderInfo;
        });
      }
    } catch (e) {
      setState(() {
        _hasConnectionError = true;
        _failedUpdateCount++;
      });
      
      // แสดง error snackbar ถ้าล้มเหลวติดต่อกัน 3 ครั้ง
      if (_failedUpdateCount >= 3 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(Icons.warning, color: Colors.white, size: 16),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'ไม่สามารถอัปเดตตำแหน่งได้ กรุณาตรวจสอบการเชื่อมต่อ',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 3),
            behavior: SnackBarBehavior.floating,
            action: SnackBarAction(
              label: 'ลองใหม่',
              textColor: Colors.white,
              onPressed: () {
                _loadRiderLocation();
              },
            ),
          ),
        );
      }
    }
  }

  void _startTracking() {
    // อัปเดตตำแหน่งไรเดอร์ทุก 15 วินาที
    _trackingTimer = Timer.periodic(Duration(seconds: 15), (timer) async {
      await _loadRiderLocation();
      
      // อัปเดตสถานะพัสดุ
      await _updateParcelStatus();
      
      // แสดง snackbar แจ้งเตือนเมื่ออัปเดต (แบบไม่รบกวน)
      if (mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.check_circle, color: Colors.white, size: 16),
                SizedBox(width: 8),
                Text('อัปเดตตำแหน่งอัตโนมัติ', style: TextStyle(fontSize: 12)),
              ],
            ),
            backgroundColor: Colors.green.withOpacity(0.8),
            duration: Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
            margin: EdgeInsets.only(bottom: 80, left: 16, right: 16),
          ),
        );
      }
    });
  }

  Future<void> _updateParcelStatus() async {
    try {
      final parcels = await ApiService.getParcels();
      final parcel = parcels.firstWhere(
        (p) => p['parcel_id'].toString() == widget.parcelId,
        orElse: () => <String, dynamic>{},
      );

      if (parcel.isNotEmpty && parcel['status'] != _currentStatus) {
        setState(() {
          _currentStatus = parcel['status'];
        });
      }
    } catch (e) {
      // ไม่ทำอะไร - ให้ระบบทำงานต่อ
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'ติดตามพัสดุ: ${widget.parcelId}',
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: Colors.blue))
          : Column(
              children: [
                // Connection error banner
                if (_hasConnectionError || _failedUpdateCount > 0)
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    color: _failedUpdateCount >= 3 ? Colors.red[100] : Colors.orange[100],
                    child: Row(
                      children: [
                        Icon(
                          _failedUpdateCount >= 3 ? Icons.error : Icons.warning,
                          color: _failedUpdateCount >= 3 ? Colors.red[700] : Colors.orange[700],
                          size: 20,
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _failedUpdateCount >= 3 
                              ? 'การเชื่อมต่อขาดหาย - ตำแหน่งอาจไม่เป็นปัจจุบัน'
                              : 'กำลังพยายามเชื่อมต่อใหม่...',
                            style: TextStyle(
                              fontSize: 12,
                              color: _failedUpdateCount >= 3 ? Colors.red[700] : Colors.orange[700],
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () async {
                            setState(() {
                              _failedUpdateCount = 0;
                              _hasConnectionError = false;
                            });
                            await _loadRiderLocation();
                          },
                          child: Text(
                            'ลองใหม่',
                            style: TextStyle(
                              fontSize: 12,
                              color: _failedUpdateCount >= 3 ? Colors.red[700] : Colors.orange[700],
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                // Status bar
                Container(
                  padding: EdgeInsets.all(16),
                  color: Colors.blue[50],
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Icon(Icons.local_shipping, color: Colors.blue),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _getStatusText(),
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.blue[700],
                              ),
                            ),
                          ),
                          // แสดง Auto-refresh indicator
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.blue[100],
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.blue[300]!),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 12,
                                  height: 12,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(Colors.blue[700]!),
                                  ),
                                ),
                                SizedBox(width: 6),
                                Text(
                                  'Auto 15s',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: Colors.blue[700],
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 8),
                      // แสดงระยะทางและเวลาโดยประมาณ
                      if (_riderLocation != null && _deliveryLocation != null)
                        Container(
                          padding: EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.green[50],
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.green[200]!),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.route, color: Colors.green[700], size: 20),
                              SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'ระยะทาง: ${_calculateDistance(_riderLocation!, _deliveryLocation!).toStringAsFixed(1)} กม.',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.green[700],
                                      ),
                                    ),
                                    Text(
                                      'เวลาโดยประมาณ: ${_calculateEstimatedTime(_riderLocation!, _deliveryLocation!)} นาที',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.green[600],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      // แสดงข้อมูลสถิติ
                      if (_riderPath.isNotEmpty && _riderLocation != null) ...[
                        SizedBox(height: 8),
                        Container(
                          padding: EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.purple[50],
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.purple[200]!),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.timeline, color: Colors.purple[700], size: 20),
                              SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'ระยะทางที่เดินทาง: ${_calculateTotalDistance().toStringAsFixed(1)} กม.',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.purple[700],
                                      ),
                                    ),
                                    Text(
                                      'จุดติดตาม: ${_riderPath.length + 1} จุด',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.purple[600],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (_riderData != null) ...[
                        SizedBox(height: 8),
                        Row(
                          children: [
                            Container(
                              padding: EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.blue,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.delivery_dining, 
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                            SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'ไรเดอร์: ${_riderData?['name'] ?? 'กำลังโหลด...'}',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.blue[700],
                                    ),
                                  ),
                                  if (_riderData?['phone'] != null)
                                    Text(
                                      'โทร: ${_riderData!['phone']}',
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: Colors.grey[600],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                if (_riderLocation != null)
                                  Container(
                                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: Colors.green[100],
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 6,
                                          height: 6,
                                          decoration: BoxDecoration(
                                            color: Colors.green[700],
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        SizedBox(width: 4),
                                        Text(
                                          'ออนไลน์',
                                          style: TextStyle(
                                            color: Colors.green[700],
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                if (_lastUpdateTime != null)
                                  Padding(
                                    padding: EdgeInsets.only(top: 4),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.access_time,
                                          size: 10,
                                          color: Colors.grey[500],
                                        ),
                                        SizedBox(width: 2),
                                        Text(
                                          _formatTime(_lastUpdateTime!),
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: Colors.grey[500],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),

                // Map with Legend
                Expanded(
                  child: Stack(
                    children: [
                      FlutterMap(
                        mapController: _mapController,
                        options: MapOptions(
                          initialCenter: _riderLocation ?? _pickupLocation ?? LatLng(13.7563, 100.5018),
                          initialZoom: 14.0,
                        ),
                        children: [
                          TileLayer(
                            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                            userAgentPackageName: 'com.example.delivery_app',
                          ),
                          // เส้นทางระหว่างจุดต่างๆ
                          PolylineLayer(
                            polylines: _buildPolylines(),
                          ),
                          MarkerLayer(
                            markers: _buildMarkers(),
                          ),
                        ],
                      ),
                      
                      // Legend
                      Positioned(
                        top: 16,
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
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'สัญลักษณ์',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                              SizedBox(height: 8),
                              _buildLegendItem(Icons.delivery_dining, Colors.blue, 'ไรเดอร์'),
                              SizedBox(height: 4),
                              _buildLegendItem(Icons.home, Colors.orange, 'จุดรับของ'),
                              SizedBox(height: 4),
                              _buildLegendItem(Icons.location_on, Colors.green, 'จุดส่งของ'),
                              SizedBox(height: 4),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 20,
                                    height: 2,
                                    decoration: BoxDecoration(
                                      color: Colors.purple.withOpacity(0.6),
                                    ),
                                  ),
                                  SizedBox(width: 6),
                                  Text(
                                    'เส้นทางไรเดอร์',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ],
                              ),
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
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () {
                                if (_riderLocation != null) {
                                  _mapController.move(_riderLocation!, 16.0);
                                }
                              },
                              icon: Icon(Icons.my_location, color: Colors.white),
                              label: Text(
                                'ตำแหน่งไรเดอร์',
                                style: TextStyle(color: Colors.white),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.blue,
                                padding: EdgeInsets.symmetric(vertical: 12),
                              ),
                            ),
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () async {
                                // รีเซ็ต error state
                                setState(() {
                                  _hasConnectionError = false;
                                  _failedUpdateCount = 0;
                                });
                                
                                // แสดง loading indicator
                                ScaffoldMessenger.of(context).clearSnackBars();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Row(
                                      children: [
                                        SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                          ),
                                        ),
                                        SizedBox(width: 12),
                                        Text('กำลังอัปเดตตำแหน่งไรเดอร์...'),
                                      ],
                                    ),
                                    backgroundColor: Colors.blue,
                                    duration: Duration(seconds: 2),
                                  ),
                                );
                                
                                await _loadRiderLocation();
                                await _updateParcelStatus();
                                
                                // แสดงผลลัพธ์
                                if (mounted) {
                                  ScaffoldMessenger.of(context).clearSnackBars();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Row(
                                        children: [
                                          Icon(Icons.check_circle, color: Colors.white, size: 16),
                                          SizedBox(width: 8),
                                          Text('อัปเดตเรียบร้อย'),
                                        ],
                                      ),
                                      backgroundColor: Colors.green,
                                      duration: Duration(seconds: 2),
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                }
                              },
                              icon: Icon(Icons.refresh, color: Colors.blue),
                              label: Text(
                                'รีเฟรช',
                                style: TextStyle(color: Colors.blue),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white,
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
    );
  }

  double _calculateDistance(LatLng point1, LatLng point2) {
    // ใช้ Haversine formula สำหรับคำนวณระยะทาง
    const double earthRadius = 6371; // รัศมีโลกในหน่วยกิโลเมตร
    
    double lat1Rad = point1.latitude * (pi / 180);
    double lat2Rad = point2.latitude * (pi / 180);
    double deltaLatRad = (point2.latitude - point1.latitude) * (pi / 180);
    double deltaLngRad = (point2.longitude - point1.longitude) * (pi / 180);

    double a = sin(deltaLatRad / 2) * sin(deltaLatRad / 2) +
        cos(lat1Rad) * cos(lat2Rad) *
        sin(deltaLngRad / 2) * sin(deltaLngRad / 2);
    double c = 2 * asin(sqrt(a));

    return earthRadius * c;
  }

  int _calculateEstimatedTime(LatLng point1, LatLng point2) {
    double distanceKm = _calculateDistance(point1, point2);
    // สมมติความเร็วเฉลี่ย 30 กม./ชม. ในเมือง
    double timeHours = distanceKm / 30.0;
    return (timeHours * 60).round(); // แปลงเป็นนาที
  }

  double _calculateTotalDistance() {
    if (_riderPath.isEmpty) return 0.0;
    
    double totalDistance = 0.0;
    List<LatLng> fullPath = [..._riderPath];
    if (_riderLocation != null) {
      fullPath.add(_riderLocation!);
    }
    
    for (int i = 0; i < fullPath.length - 1; i++) {
      totalDistance += _calculateDistance(fullPath[i], fullPath[i + 1]);
    }
    
    return totalDistance;
  }

  String _formatTime(DateTime time) {
    final now = DateTime.now();
    final difference = now.difference(time);
    
    if (difference.inMinutes < 1) {
      return 'เมื่อสักครู่';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes} นาทีที่แล้ว';
    } else if (difference.inHours < 24) {
      return '${difference.inHours} ชั่วโมงที่แล้ว';
    } else {
      return '${time.day}/${time.month} ${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
    }
  }

  void _callRider() {
    if (_riderData?['phone'] != null) {
      showDialog(
        context: context,
        builder: (BuildContext context) {
          return AlertDialog(
            title: Text('โทรหาไรเดอร์'),
            content: Text('คุณต้องการโทรหา ${_riderData!['name']} หมายเลข ${_riderData!['phone']} หรือไม่?'),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop();
                },
                child: Text('ยกเลิก'),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  // ในแอปจริงจะใช้ url_launcher เพื่อโทรออก
                  // launch('tel:${_riderData!['phone']}');
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('กำลังโทรหา ${_riderData!['phone']}...'),
                      backgroundColor: Colors.green,
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                child: Text('โทร', style: TextStyle(color: Colors.white)),
              ),
            ],
          );
        },
      );
    }
  }

  String _getStatusText() {
    // ใช้ status text ตาม backend constants
    switch (_currentStatus) {
      case 1:
        return 'รอไรเดอร์รับงาน';
      case 2:
        return 'ไรเดอร์รับงานแล้ว';
      case 3:
        return 'ไรเดอร์รับสินค้าแล้ว';
      case 4:
        return 'ส่งสำเร็จแล้ว';
      default:
        return 'ไม่ทราบสถานะ';
    }
  }

  List<Polyline> _buildPolylines() {
    List<Polyline> polylines = [];

    // เส้นทางจากจุดรับของไปยังไรเดอร์ (ถ้าไรเดอร์ยังไม่ถึงจุดรับ)
    if (_pickupLocation != null && _riderLocation != null && _currentStatus <= 2) {
      polylines.add(
        Polyline(
          points: [_pickupLocation!, _riderLocation!],
          strokeWidth: 3.0,
          color: Colors.orange.withOpacity(0.7),
        ),
      );
    }

    // เส้นทางจากไรเดอร์ไปยังจุดส่งของ (ถ้าไรเดอร์รับของแล้ว)
    if (_riderLocation != null && _deliveryLocation != null && _currentStatus >= 3) {
      polylines.add(
        Polyline(
          points: [_riderLocation!, _deliveryLocation!],
          strokeWidth: 3.0,
          color: Colors.green.withOpacity(0.7),
        ),
      );
    }

    // เส้นทางจากจุดรับไปจุดส่ง (เส้นทางหลัก)
    if (_pickupLocation != null && _deliveryLocation != null) {
      polylines.add(
        Polyline(
          points: [_pickupLocation!, _deliveryLocation!],
          strokeWidth: 2.0,
          color: Colors.blue.withOpacity(0.5),
        ),
      );
    }

    // แสดงประวัติการเคลื่อนไหวของไรเดอร์
    if (_riderPath.isNotEmpty) {
      List<LatLng> fullPath = [..._riderPath];
      if (_riderLocation != null) {
        fullPath.add(_riderLocation!);
      }
      
      if (fullPath.length > 1) {
        polylines.add(
          Polyline(
            points: fullPath,
            strokeWidth: 3.0,
            color: Colors.purple.withOpacity(0.6),
          ),
        );
      }
    }

    return polylines;
  }

  List<Marker> _buildMarkers() {
    List<Marker> markers = [];

    // Rider marker (with animation effect)
    if (_riderLocation != null) {
      markers.add(
        Marker(
          point: _riderLocation!,
          child: Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: Colors.blue,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: [
                BoxShadow(
                  color: Colors.blue.withOpacity(0.3),
                  spreadRadius: 5,
                  blurRadius: 10,
                ),
              ],
            ),
            child: Icon(
              Icons.delivery_dining,
              color: Colors.white,
              size: 28,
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
          child: Container(
            width: 35,
            height: 35,
            decoration: BoxDecoration(
              color: Colors.orange,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
            ),
            child: Icon(
              Icons.home,
              color: Colors.white,
              size: 18,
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
          child: Container(
            width: 35,
            height: 35,
            decoration: BoxDecoration(
              color: Colors.green,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
            ),
            child: Icon(
              Icons.location_on,
              color: Colors.white,
              size: 18,
            ),
          ),
        ),
      );
    }

    return markers;
  }

  Widget _buildLegendItem(IconData icon, Color color, String label) {
    return Row(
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
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}