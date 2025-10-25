import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:convert';
import 'dart:io';
import 'package:latlong2/latlong.dart';
import '../services/api_service.dart';

import '../widgets/map_view_widget.dart';
import '../widgets/rider_history_screen.dart';
import '../widgets/rider_delivery_map_screen.dart';

class CurrentTaskPage extends StatefulWidget {
  final String riderId;
  
  const CurrentTaskPage({
    super.key,
    required this.riderId,
  });

  @override
  State<CurrentTaskPage> createState() => _CurrentTaskPageState();
}

class _CurrentTaskPageState extends State<CurrentTaskPage> {
  List<Map<String, dynamic>> _deliveries = [];
  bool _isLoading = true;
  String? _error;
  bool _isUpdating = false;
  Set<String> _processingParcels = {}; // ป้องกันการกดซ้ำ

  @override
  void initState() {
    super.initState();
    _loadRiderDeliveries();
  }

  Future<void> _loadRiderDeliveries() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      // ดึงรายการงานที่พร้อมให้ไรเดอร์รับ (status = 1)
      final deliveries = await ApiService.getAvailableParcels();
      
      setState(() {
        _deliveries = deliveries;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = 'ไม่สามารถโหลดข้อมูลงานได้: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _acceptParcel(String parcelId) async {
    // ป้องกันการกดซ้ำ - ตรวจสอบว่ากำลังประมวลผลอยู่หรือไม่
    if (_processingParcels.contains(parcelId)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('กำลังประมวลผลงานนี้อยู่ กรุณารอสักครู่'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() {
      _isUpdating = true;
      _processingParcels.add(parcelId); // ป้องกันการกดซ้ำ
    });

    try {
      // เรียก API รับงาน (backend จะตรวจสอบว่าไรเดอร์มีงานค้างหรือไม่)
      final result = await ApiService.acceptParcel(
        parcelId: parcelId,
        riderId: widget.riderId,
      );
      
      if (result != null && result['error'] != true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('รับงานสำเร็จ'),
            backgroundColor: Colors.green,
          ),
        );
        
        // ลบงานออกจากรายการและไปหน้าแมพ
        setState(() {
          _deliveries.removeWhere((d) => d['parcel_id'].toString() == parcelId);
        });
        
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => RiderDeliveryMapScreen(
              parcelId: parcelId,
              riderId: widget.riderId,
            ),
          ),
        );
      } else {
        // จัดการ error จาก backend
        String errorMessage = 'เกิดข้อผิดพลาดในการรับงาน';
        
        if (result != null && result['message'] != null) {
          errorMessage = result['message'];
          
          // ถ้างานถูกรับไปแล้ว ให้รีเฟรชรายการ
          if (errorMessage.contains('already') || 
              errorMessage.contains('taken') || 
              errorMessage.contains('ถูกรับ')) {
            errorMessage = 'งานนี้ถูกไรเดอร์คนอื่นรับไปแล้ว';
            _loadRiderDeliveries();
          }
        }
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('เกิดข้อผิดพลาด: ไม่สามารถเชื่อมต่อกับเซิร์ฟเวอร์'),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 3),
        ),
      );
      
      // รีเฟรชรายการเพื่อให้แน่ใจว่าข้อมูลเป็นปัจจุบัน
      _loadRiderDeliveries();
    } finally {
      setState(() {
        _isUpdating = false;
        _processingParcels.remove(parcelId);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE5E7EB),
      body: Column(
        children: [
          // Custom AppBar
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.green,
            child: SafeArea(
              child: Row(
                children: [
                  const Text(
                    "งานของฉัน",
                    style: TextStyle(
                      fontFamily: "Kanit",
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      fontSize: 18,
                    ),
                  ),
                  Spacer(),
                  IconButton(
                    onPressed: () => _showLogoutDialog(),
                    icon: Icon(
                      Icons.logout,
                      color: Colors.white,
                    ),
                    tooltip: 'ออกจากระบบ',
                  ),
                ],
              ),
            ),
          ),
          // Body
          Expanded(
            child: SafeArea(
              top: false,
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.error_outline,
                                size: 64,
                                color: Colors.grey[400],
                              ),
                              const SizedBox(height: 16),
                              Text(
                                _error!,
                                style: const TextStyle(
                                  fontSize: 16,
                                  color: Colors.grey,
                                  fontFamily: "Kanit",
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 16),
                              ElevatedButton(
                                onPressed: _loadRiderDeliveries,
                                child: const Text('ลองใหม่'),
                              ),
                            ],
                          ),
                        )
                      : _deliveries.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.work_off_outlined,
                                    size: 64,
                                    color: Colors.grey,
                                  ),
                                  const SizedBox(height: 16),
                                  const Text(
                                    'ไม่มีงานในขณะนี้',
                                    style: TextStyle(
                                      fontSize: 18,
                                      color: Colors.grey,
                                      fontFamily: "Kanit",
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'กลับไปหน้าหลักเพื่อรับงานใหม่',
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: Colors.grey,
                                      fontFamily: "Kanit",
                                    ),
                                  ),
                                  const SizedBox(height: 24),
                                  ElevatedButton(
                                    onPressed: () {
                                      _loadRiderDeliveries();
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.green,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 32, 
                                        vertical: 12
                                      ),
                                    ),
                                    child: const Text(
                                      'รีเฟรช',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontFamily: "Kanit",
                                        fontSize: 16,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : RefreshIndicator(
                              onRefresh: _loadRiderDeliveries,
                              child: ListView.builder(
                                itemCount: _deliveries.length,
                                itemBuilder: (context, index) {
                                  final delivery = _deliveries[index];
                                  return _buildDeliveryCard(delivery);
                                },
                              ),
                            ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        color: Colors.white,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            BottomNavItem(
              icon: Icons.home,
              label: 'หน้าหลัก',
              color: Colors.green,
              onTap: null, // Current page
            ),
            BottomNavItem(
              icon: Icons.history,
              label: 'ประวัติ',
              color: Colors.grey,
              onTap: () {
                // ใช้ RiderHistoryScreen widget โดยตรง เพราะไม่มี route
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => RiderHistoryScreen(riderId: widget.riderId),
                  ),
                );
              },
            ),
            BottomNavItem(
              icon: Icons.person,
              label: 'โปรไฟล์',
              color: Colors.grey,
              onTap: () {
                Navigator.pushNamedAndRemoveUntil(context, '/rider-profile', (route) => false);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDeliveryCard(Map<String, dynamic> delivery) {
    final parcel = delivery; // ข้อมูลจาก getAvailableParcels คือ parcel เลย
    final deliveryStatus = delivery['status'] ?? 0;
    
    String statusText = 'ไม่ทราบสถานะ';
    Color statusColor = Colors.grey;
    
    switch (deliveryStatus) {
      case 0:
        statusText = 'รอไรเดอร์';
        statusColor = Colors.orange;
        break;
      case 1:
        statusText = 'พร้อมรับงาน';
        statusColor = Colors.green;
        break;
      case 2:
        statusText = 'กำลังส่ง';
        statusColor = Colors.blue;
        break;
      case 3:
        statusText = 'ส่งสำเร็จ';
        statusColor = Colors.green;
        break;
    }

    return Container(
      margin: const EdgeInsets.all(8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 1,
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                parcel?['description'] ?? 'ไม่ระบุชื่อสินค้า',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  fontFamily: "Kanit",
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  statusText,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    fontFamily: "Kanit",
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'รหัสพัสดุ: ${parcel?['parcel_id'] ?? 'ไม่ระบุ'}',
            style: const TextStyle(
              fontSize: 14,
              color: Colors.grey,
              fontFamily: "Kanit",
            ),
          ),
          const SizedBox(height: 16),
          // ปุ่มดูรายละเอียดสำหรับทุกสถานะ
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _showJobDetails(delivery),
                  icon: Icon(Icons.info_outline, color: Colors.blue),
                  label: Text(
                    'ดูรายละเอียด',
                    style: TextStyle(
                      color: Colors.blue,
                      fontFamily: "Kanit",
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    side: BorderSide(color: Colors.blue),
                    padding: EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              if (deliveryStatus == 1) ...[
                SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: (_isUpdating || _processingParcels.contains(delivery['parcel_id'].toString()))
                        ? null
                        : () => _acceptParcel(
                              delivery['parcel_id'].toString(),
                            ),
                    icon: Icon(Icons.check_circle, color: Colors.white),
                    label: (_isUpdating || _processingParcels.contains(delivery['parcel_id'].toString()))
                        ? SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                        : Text(
                            'รับงาน',
                            style: TextStyle(
                              color: Colors.white,
                              fontFamily: "Kanit",
                            ),
                          ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      padding: EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  void _showJobDetails(Map<String, dynamic> delivery) {
    final itemImage = delivery['item_image'];
    final senderImage = delivery['sender']?['profile_image'];
    final receiverImage = delivery['receiver']?['profile_image'];
    
    // ดึงพิกัดจุดส่ง (จุดหมายปลายทาง)
    final receiverAddresses = delivery['receiver']?['addresses'] as List?;
    LatLng? deliveryLocation;
    if (receiverAddresses != null && receiverAddresses.isNotEmpty) {
      final address = receiverAddresses[0];
      if (address['latitude'] != null && address['longitude'] != null) {
        try {
          final lat = double.parse(address['latitude'].toString());
          final lng = double.parse(address['longitude'].toString());
          
          // ตรวจสอบว่าพิกัดถูกต้อง (ไม่เป็น NaN, Infinity และอยู่ในช่วงที่ถูกต้อง)
          if (!lat.isNaN && !lat.isInfinite && !lng.isNaN && !lng.isInfinite &&
              lat >= -90 && lat <= 90 && lng >= -180 && lng <= 180) {
            deliveryLocation = LatLng(lat, lng);
          }
        } catch (e) {
          // ถ้า parse ไม่ได้ ให้ deliveryLocation เป็น null
        }
      }
    }
    
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Container(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header
                Container(
                  padding: EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.green,
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(16),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline, color: Colors.white),
                      SizedBox(width: 8),
                      Text(
                        'รายละเอียดงาน',
                        style: TextStyle(
                          fontFamily: "Kanit",
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          fontSize: 18,
                        ),
                      ),
                      Spacer(),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: Icon(Icons.close, color: Colors.white),
                      ),
                    ],
                  ),
                ),
                
                // Content
                Flexible(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // รูปภาพสินค้า
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'รูปภาพสินค้า',
                              style: TextStyle(
                                fontFamily: "Kanit",
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            SizedBox(height: 8),
                            if (itemImage != null && itemImage.toString().isNotEmpty && itemImage != 'null')
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: _buildImage(itemImage.toString(), 200),
                              )
                            else
                              Container(
                                height: 150,
                                decoration: BoxDecoration(
                                  color: Colors.grey[200],
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.grey[300]!),
                                ),
                                child: Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.image_not_supported, size: 48, color: Colors.grey),
                                      SizedBox(height: 8),
                                      Text(
                                        'ผู้ส่งไม่ได้ถ่ายภาพสินค้า',
                                        style: TextStyle(
                                          fontFamily: "Kanit",
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            SizedBox(height: 16),
                          ],
                        ),
                        
                        _buildDetailRow('รหัสพัสดุ:', '${delivery['parcel_id'] ?? 'ไม่ระบุ'}'),
                        _buildDetailRow('ชื่อสินค้า:', '${delivery['description'] ?? 'ไม่ระบุ'}'),
                        SizedBox(height: 16),
                        
                        // ผู้ส่ง
                        Container(
                          padding: EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.green[50],
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.green[200]!),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    margin: EdgeInsets.only(right: 12),
                                    child: ClipOval(
                                      child: (senderImage != null && senderImage.toString().isNotEmpty && senderImage != 'null')
                                          ? _buildImage(senderImage.toString(), 50)
                                          : Container(
                                              width: 50,
                                              height: 50,
                                              color: Colors.green[200],
                                              child: Icon(Icons.person, color: Colors.green[700], size: 30),
                                            ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Text(
                                      'ผู้ส่ง',
                                      style: TextStyle(
                                        fontFamily: "Kanit",
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                        color: Colors.green[700],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: 8),
                              _buildDetailRow('ชื่อ:', '${delivery['sender']?['username'] ?? 'ไม่ระบุ'}'),
                              _buildDetailRow('เบอร์:', '${delivery['sender']?['phone'] ?? 'ไม่ระบุ'}'),
                              _buildDetailRow('ที่อยู่:', _getSenderAddress(delivery)),
                            ],
                          ),
                        ),
                        SizedBox(height: 16),
                        
                        // ผู้รับ
                        Container(
                          padding: EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.orange[50],
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.orange[200]!),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    margin: EdgeInsets.only(right: 12),
                                    child: ClipOval(
                                      child: (receiverImage != null && receiverImage.toString().isNotEmpty && receiverImage != 'null')
                                          ? _buildImage(receiverImage.toString(), 50)
                                          : Container(
                                              width: 50,
                                              height: 50,
                                              color: Colors.orange[200],
                                              child: Icon(Icons.person, color: Colors.orange[700], size: 30),
                                            ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Text(
                                      'ผู้รับ',
                                      style: TextStyle(
                                        fontFamily: "Kanit",
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                        color: Colors.orange[700],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: 8),
                              _buildDetailRow('ชื่อ:', '${delivery['receiver']?['username'] ?? 'ไม่ระบุ'}'),
                              _buildDetailRow('เบอร์:', '${delivery['receiver']?['phone'] ?? 'ไม่ระบุ'}'),
                              _buildDetailRow('ที่อยู่:', _getReceiverAddress(delivery)),
                            ],
                          ),
                        ),
                        SizedBox(height: 16),
                        
                        // แผนที่จุดหมายปลายทาง
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'จุดหมายปลายทาง (ที่อยู่ผู้รับ)',
                              style: TextStyle(
                                fontFamily: "Kanit",
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            SizedBox(height: 8),
                            if (deliveryLocation != null)
                              Container(
                                height: 200,
                                child: MapViewWidget(
                                  deliveryLocation: deliveryLocation,
                                  showRoute: false,
                                  height: 200,
                                ),
                              )
                            else
                              Container(
                                height: 200,
                                decoration: BoxDecoration(
                                  color: Colors.grey[200],
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.grey[300]!),
                                ),
                                child: Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.location_off, size: 48, color: Colors.grey),
                                      SizedBox(height: 8),
                                      Text(
                                        'ไม่มีข้อมูลพิกัด',
                                        style: TextStyle(
                                          fontFamily: "Kanit",
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            SizedBox(height: 8),
                            Row(
                              children: [
                                Icon(Icons.location_on, color: Colors.red, size: 16),
                                SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    _getReceiverAddress(delivery),
                                    style: TextStyle(
                                      fontFamily: "Kanit",
                                      fontSize: 12,
                                      color: Colors.grey[600],
                                    ),
                                  ),
                                ),
                              ],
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
        );
      },
    );
  }
  
  Widget _buildImage(String imageData, double size) {
    // ตรวจสอบว่าเป็น URL หรือ base64
    if (imageData.startsWith('http://') || imageData.startsWith('https://')) {
      return Image.network(
        imageData,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return Container(
            width: size,
            height: size,
            color: Colors.grey[300],
            child: Icon(Icons.broken_image, color: Colors.grey),
          );
        },
      );
    }
    
    // ถ้าเป็น base64
    try {
      String cleanBase64 = imageData;
      if (imageData.startsWith('data:image')) {
        if (imageData.contains(',')) {
          cleanBase64 = imageData.split(',')[1];
        }
      }
      
      final imageBytes = base64Decode(cleanBase64);
      return Image.memory(
        imageBytes,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return Container(
            width: size,
            height: size,
            color: Colors.grey[300],
            child: Icon(Icons.broken_image, color: Colors.grey),
          );
        },
      );
    } catch (e) {
      return Container(
        width: size,
        height: size,
        color: Colors.grey[300],
        child: Icon(Icons.image_not_supported, color: Colors.grey),
      );
    }
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: TextStyle(
                fontFamily: "Kanit",
                fontWeight: FontWeight.w500,
                color: Colors.grey[600],
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontFamily: "Kanit",
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _getSenderAddress(Map<String, dynamic> delivery) {
    final addresses = delivery['sender']?['addresses'] as List?;
    if (addresses != null && addresses.isNotEmpty) {
      return addresses[0]['address_text'] ?? 'ไม่ระบุที่อยู่';
    }
    return 'ไม่ระบุที่อยู่';
  }

  String _getReceiverAddress(Map<String, dynamic> delivery) {
    final addresses = delivery['receiver']?['addresses'] as List?;
    if (addresses != null && addresses.isNotEmpty) {
      return addresses[0]['address_text'] ?? 'ไม่ระบุที่อยู่';
    }
    return 'ไม่ระบุที่อยู่';
  }

  void _showLogoutDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(
            'ออกจากระบบ',
            style: TextStyle(
              fontFamily: "Kanit",
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Text(
            'คุณต้องการออกจากระบบหรือไม่?',
            style: TextStyle(
              fontFamily: "Kanit",
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                'ยกเลิก',
                style: TextStyle(
                  fontFamily: "Kanit",
                  color: Colors.grey,
                ),
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _logout();
              },
              child: Text(
                'ออกจากระบบ',
                style: TextStyle(
                  fontFamily: "Kanit",
                  color: Colors.red,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _logout() {
    // ล้างข้อมูลและกลับไปหน้า login
    Navigator.pushNamedAndRemoveUntil(
      context,
      '/login',
      (route) => false,
    );
  }
}

// Bottom navigation item widget
class BottomNavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  const BottomNavItem({
    Key? key,
    required this.icon,
    required this.label,
    required this.color,
    this.onTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color),
          const SizedBox(height: 4),
          Text(label, style: TextStyle(color: color, fontSize: 12)),
        ],
      ),
    );
  }
}