import 'package:flutter/material.dart';
import 'package:delivery_app/services/auth_service.dart';
import 'package:delivery_app/widgets/map_picker_screen.dart';
import 'package:latlong2/latlong.dart';
import '../services/api_service.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:math' as math;

class UserProfileScreen extends StatefulWidget {
  const UserProfileScreen({Key? key}) : super(key: key);

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  bool _isLoading = true;
  Map<String, dynamic>? _currentUser;
  List<Map<String, dynamic>> _userAddresses = [];

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final authService = AuthService();
      final userData = authService.currentUser;
      
      // โหลดข้อมูลที่อยู่จาก API
      if (userData != null && userData['user_id'] != null) {
        try {
          final addresses = await ApiService.getUserAddresses(userData['user_id'].toString());
          setState(() {
            _userAddresses = addresses;
          });
        } catch (e) {
          setState(() {
            _userAddresses = [];
          });
        }
      }
      
      setState(() {
        _currentUser = userData;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Widget _buildProfileImage(String? profileImage) {
    // แสดงรูปโปรไฟล์ หรือไอคอนเริ่มต้นถ้าไม่มีรูป
    if (profileImage == null || profileImage.isEmpty || profileImage == 'null') {
      return Container(
        width: 120,
        height: 120,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.blue[100],
          border: Border.all(color: Colors.blue, width: 3),
        ),
        child: Icon(
          Icons.person,
          size: 60,
          color: Colors.blue,
        ),
      );
    }

    // ตรวจสอบว่าเป็น URL หรือ base64
    if (profileImage.startsWith('http://') || profileImage.startsWith('https://')) {
      // แสดงรูปจาก URL
      return Container(
        width: 120,
        height: 120,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Colors.blue, width: 3),
        ),
        child: ClipOval(
          child: Image.network(
            profileImage,
            fit: BoxFit.cover,
            loadingBuilder: (context, child, loadingProgress) {
              if (loadingProgress == null) return child;
              return Container(
                color: Colors.blue[100],
                child: Center(
                  child: CircularProgressIndicator(
                    value: loadingProgress.expectedTotalBytes != null
                        ? loadingProgress.cumulativeBytesLoaded / loadingProgress.expectedTotalBytes!
                        : null,
                  ),
                ),
              );
            },
            errorBuilder: (context, error, stackTrace) {
              return Container(
                color: Colors.orange[100],
                child: Icon(
                  Icons.broken_image,
                  size: 60,
                  color: Colors.orange,
                ),
              );
            },
          ),
        ),
      );
    }

    // ถ้าเป็น base64 ให้ decode และแสดง
    try {
      String cleanBase64 = profileImage;
      
      if (profileImage.startsWith('data:image')) {
        if (profileImage.contains(',')) {
          cleanBase64 = profileImage.split(',')[1];
        }
      }
      
      final imageBytes = base64Decode(cleanBase64);
      
      return Container(
        width: 120,
        height: 120,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Colors.blue, width: 3),
        ),
        child: ClipOval(
          child: Image.memory(
            imageBytes,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) {
              return Container(
                color: Colors.blue[100],
                child: Icon(
                  Icons.person,
                  size: 60,
                  color: Colors.blue,
                ),
              );
            },
          ),
        ),
      );
    } catch (e) {
      // ถ้า decode ไม่สำเร็จ แสดงไอคอนเริ่มต้น
      return Container(
        width: 120,
        height: 120,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.red[100],
          border: Border.all(color: Colors.red, width: 3),
        ),
        child: Icon(
          Icons.error,
          size: 60,
          color: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE5E7EB),
      appBar: AppBar(
        title: const Text(
          'โปรไฟล์ผู้ใช้',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () {
            // ตรวจสอบว่ามี route ให้ pop ไหม
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            } else {
              // ถ้าไม่มี route ให้ pop ให้ไปหน้าหลัก
              Navigator.pushReplacementNamed(context, '/user-home');
            }
          },
        ),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : _currentUser == null
              ? const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.person_off,
                        size: 64,
                        color: Colors.grey,
                      ),
                      SizedBox(height: 16),
                      Text(
                        'ไม่พบข้อมูลผู้ใช้',
                        style: TextStyle(
                          fontSize: 18,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                )
              : SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Profile Image Section
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.1),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            _buildProfileImage(_currentUser!['profile_image']?.toString()),
                            const SizedBox(height: 16),
                            Text(
                              _currentUser!['username']?.toString() ?? 'ไม่ระบุชื่อ',
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.blue[50],
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                'ผู้ใช้งาน',
                                style: TextStyle(
                                  color: Colors.blue[700],
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      
                      const SizedBox(height: 20),
                      
                      // User Information Card
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.1),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.info_outline, color: Colors.blue, size: 24),
                                const SizedBox(width: 8),
                                const Text(
                                  'ข้อมูลส่วนตัว',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black87,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 20),
                            _buildInfoRow(
                              Icons.person,
                              'ชื่อผู้ใช้',
                              _currentUser!['username']?.toString() ?? 'ไม่ระบุ',
                              Colors.blue,
                            ),
                            const SizedBox(height: 16),
                            _buildInfoRow(
                              Icons.phone,
                              'เบอร์โทรศัพท์',
                              _currentUser!['phone']?.toString() ?? 'ไม่ระบุ',
                              Colors.green,
                            ),

                            const SizedBox(height: 16),
                            _buildInfoRow(
                              Icons.location_on,
                              'จำนวนที่อยู่',
                              '${_userAddresses.length} ที่อยู่',
                              Colors.purple,
                            ),
                          ],
                        ),
                      ),

                      
                      const SizedBox(height: 20),

                      // Address Management Section
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.1),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.location_on, color: Colors.orange, size: 24),
                                    const SizedBox(width: 8),
                                    const Text(
                                      'ที่อยู่ของฉัน',
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.black87,
                                      ),
                                    ),
                                  ],
                                ),
                                ElevatedButton.icon(
                                  onPressed: _showAddAddressDialog,
                                  icon: Icon(Icons.add, size: 18),
                                  label: Text('เพิ่ม'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.green,
                                    foregroundColor: Colors.white,
                                    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            if (_userAddresses.isEmpty)
                              Container(
                                padding: EdgeInsets.all(24),
                                decoration: BoxDecoration(
                                  color: Colors.orange[50],
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.orange[200]!),
                                ),
                                child: Column(
                                  children: [
                                    Icon(Icons.location_off, color: Colors.orange, size: 48),
                                    SizedBox(height: 12),
                                    Text(
                                      'ยังไม่มีที่อยู่',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                    SizedBox(height: 4),
                                    Text(
                                      'กดปุ่ม "เพิ่ม" เพื่อเพิ่มที่อยู่ของคุณ',
                                      style: TextStyle(color: Colors.grey[600]),
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                ),
                              )
                            else
                              ..._userAddresses.asMap().entries.map((entry) {
                                final index = entry.key;
                                final address = entry.value;
                                final isFirst = index == 0;

                                return Container(
                                  margin: EdgeInsets.only(bottom: 12),
                                  padding: EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: isFirst ? Colors.blue[50] : Colors.grey[50],
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: isFirst ? Colors.blue[200]! : Colors.grey[200]!,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.location_on,
                                        color: isFirst ? Colors.blue : Colors.grey,
                                        size: 28,
                                      ),
                                      SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    address['address_text']?.toString() ?? 'ไม่มีข้อมูล',
                                                    style: TextStyle(
                                                      fontWeight: isFirst ? FontWeight.bold : FontWeight.normal,
                                                      fontSize: 14,
                                                    ),
                                                  ),
                                                ),
                                                if (isFirst)
                                                  Container(
                                                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                    decoration: BoxDecoration(
                                                      color: Colors.blue,
                                                      borderRadius: BorderRadius.circular(12),
                                                    ),
                                                    child: Text(
                                                      'หลัก',
                                                      style: TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 10,
                                                        fontWeight: FontWeight.bold,
                                                      ),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                            SizedBox(height: 4),
                                            Text(
                                              'พิกัด: ${address['latitude']?.toStringAsFixed(6) ?? '0'}, ${address['longitude']?.toStringAsFixed(6) ?? '0'}',
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: Colors.grey[600],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      // ปุ่มลบ (ไม่แสดงถ้าเป็นที่อยู่หลัก)
                                      if (!isFirst)
                                        IconButton(
                                          onPressed: () => _confirmDeleteAddress(
                                            address['address_id']?.toString() ?? '',
                                            address['address_text']?.toString() ?? '',
                                          ),
                                          icon: Icon(Icons.delete, color: Colors.red),
                                          tooltip: 'ลบที่อยู่',
                                        ),
                                    ],
                                  ),
                                );
                              }).toList(),
                          ],
                        ),
                      ),
                      
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
    );
  }

  Future<void> _confirmDeleteAddress(String addressId, String addressText) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Row(
            children: [
              Icon(Icons.warning, color: Colors.orange),
              SizedBox(width: 8),
              Text('ยืนยันการลบ'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('คุณต้องการลบที่อยู่นี้หรือไม่?'),
              SizedBox(height: 12),
              Container(
                padding: EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red[200]!),
                ),
                child: Row(
                  children: [
                    Icon(Icons.location_on, color: Colors.red, size: 20),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        addressText,
                        style: TextStyle(fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text('ยกเลิก'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
              ),
              child: Text('ลบ'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await _deleteAddress(addressId);
    }
  }

  Future<void> _deleteAddress(String addressId) async {
    // แสดง loading
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Center(
        child: Card(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('กำลังลบที่อยู่...'),
              ],
            ),
          ),
        ),
      ),
    );

    try {
      final userId = _currentUser!['user_id'].toString();
      final result = await ApiService.deleteUserAddress(
        userId: userId,
        addressId: addressId,
      );

      // ปิด loading
      Navigator.pop(context);

      if (result != null && result['error'] != true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white),
                SizedBox(width: 8),
                Text('ลบที่อยู่สำเร็จ'),
              ],
            ),
            backgroundColor: Colors.green,
          ),
        );
        // รีโหลดข้อมูล
        _loadUserData();
      } else {
        throw Exception(result?['message'] ?? 'ไม่สามารถลบที่อยู่ได้');
      }
    } catch (e) {
      // ปิด loading
      Navigator.pop(context);
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(Icons.error, color: Colors.white),
              SizedBox(width: 8),
              Expanded(child: Text('เกิดข้อผิดพลาด: $e')),
            ],
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _showAddAddressDialog() async {
    try {
      // เปิดแผนที่ให้เลือกตำแหน่งเลย (เหมือนตอนสมัคร)
      final result = await Navigator.push<Map<String, dynamic>>(
        context,
        MaterialPageRoute(
          builder: (context) => MapPickerScreen(
            title: 'เลือกตำแหน่งที่อยู่',
          ),
        ),
      );

      if (result != null) {
        final position = result['position'] as LatLng;
        final addressFromMap = result['address'] as String;

        // แสดง loading
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => Center(
            child: Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text('กำลังบันทึกที่อยู่...'),
                  ],
                ),
              ),
            ),
          ),
        );

        try {
          // บันทึกลงฐานข้อมูล
          final userId = _currentUser!['user_id'].toString();
          final addResult = await ApiService.addUserAddress(
            userId: userId,
            addressText: addressFromMap,
            latitude: position.latitude,
            longitude: position.longitude,
          );

          // ปิด loading
          Navigator.pop(context);

          if (addResult != null && addResult['error'] != true) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Row(
                  children: [
                    Icon(Icons.check_circle, color: Colors.white),
                    SizedBox(width: 8),
                    Expanded(child: Text('เพิ่มที่อยู่สำเร็จ')),
                  ],
                ),
                backgroundColor: Colors.green,
              ),
            );
            // รีโหลดข้อมูล
            _loadUserData();
          } else {
            throw Exception(addResult?['message'] ?? 'ไม่สามารถบันทึกที่อยู่ได้');
          }
        } catch (e) {
          // ปิด loading
          Navigator.pop(context);
          
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  Icon(Icons.error, color: Colors.white),
                  SizedBox(width: 8),
                  Expanded(child: Text('เกิดข้อผิดพลาด: $e')),
                ],
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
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
  
  Widget _buildInfoRow(IconData icon, String label, String value, Color iconColor) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: iconColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}