import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:convert';
import 'package:latlong2/latlong.dart';
import 'package:delivery_app/models/user.dart';
import 'package:delivery_app/models/address.dart';
import 'package:delivery_app/services/auth_service.dart';
import 'package:delivery_app/services/api_service.dart';
import 'package:delivery_app/widgets/map_picker_screen.dart';

class UserRegisterScreen extends StatefulWidget {
  @override
  _UserRegisterScreenState createState() => _UserRegisterScreenState();
}

class _UserRegisterScreenState extends State<UserRegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();
  final _addressController = TextEditingController();
  PlatformFile? _profileImage;
  bool _isLoading = false;
  LatLng? _selectedLocation;
  String? _selectedAddress;

  Future<void> pickProfileImage() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png', 'gif', 'bmp', 'webp'],
        allowMultiple: false,
        withData: true,
        withReadStream: false,
      );
      
      if (result != null && result.files.isNotEmpty) {
        final file = result.files.first;
        if (file.bytes != null) {
          setState(() {
            _profileImage = file;
          });
        }
      } else {
        // ไม่ได้เลือกไฟล์
      }
    } catch (e) {
      print('Error picking file: $e');
    }
  }

  Future<void> _selectLocationFromMap() async {
    try {
      final result = await Navigator.push<Map<String, dynamic>>(
        context,
        MaterialPageRoute(
          builder: (context) => MapPickerScreen(
            title: 'เลือกที่อยู่ของคุณ',
            initialPosition: _selectedLocation,
          ),
        ),
      );

      if (result != null) {
        final position = result['position'] as LatLng;
        final address = result['address'] as String;

        setState(() {
          _selectedLocation = position;
          _selectedAddress = address;
          _addressController.text = address;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('เลือกตำแหน่งสำเร็จ')),
        );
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

  Future<void> _registerUser() async {
    if (_formKey.currentState!.validate()) {
      // ตรวจสอบรูปภาพโปรไฟล์
      if (_profileImage == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('กรุณาเลือกรูปภาพโปรไฟล์'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      // ตรวจสอบที่อยู่
      if (_selectedLocation == null || _addressController.text.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('กรุณาเลือกที่อยู่จากแผนที่'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      setState(() {
        _isLoading = true;
      });

      try {
        // Create a default address for the user
        final defaultAddress = Address(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          label: 'Home',
          street: _addressController.text,
          city: 'Bangkok',
          postalCode: '10110',
          latitude: _selectedLocation?.latitude ?? 13.7563,
          longitude: _selectedLocation?.longitude ?? 100.5018,
        );

        // Convert profile image to base64 if selected
        String? profileImageBase64;
        if (_profileImage != null && _profileImage!.bytes != null) {
          profileImageBase64 = 'data:image/jpeg;base64,${base64Encode(_profileImage!.bytes!)}';
        }

        final authService = AuthService();
        final user = await authService.registerUser(
          username: _nameController.text,
          phone: _phoneController.text,
          password: _passwordController.text,
          profileImage: profileImageBase64,
        );

        if (user != null && user['user_id'] != null) {
          // บันทึกที่อยู่ลงฐานข้อมูล
          try {
            print('📍 Saving address for new user: ${user['user_id']}');
            final addressResult = await ApiService.addUserAddress(
              userId: user['user_id'].toString(),
              addressText: _addressController.text,
              latitude: _selectedLocation?.latitude ?? 13.7563,
              longitude: _selectedLocation?.longitude ?? 100.5018,
            );
            print('✅ Address saved: $addressResult');
          } catch (e) {
            print('❌ Error saving address: $e');
            // ไม่ block การสมัคร ถ้าบันทึกที่อยู่ไม่สำเร็จ
          }

          setState(() {
            _isLoading = false;
          });

          // Registration successful
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('ลงทะเบียนสำเร็จ')),
            );
            Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
          }
        } else {
          setState(() {
            _isLoading = false;
          });
        }
      } catch (e) {
        setState(() {
          _isLoading = false;
        });
        
        if (mounted) {
          String errorMessage = 'เกิดข้อผิดพลาด กรุณาลองใหม่อีกครั้ง';
          
          // Check if it's a specific error we want to handle
          if (e.toString().contains('User with this phone already exists')) {
            errorMessage = 'หมายเลขโทรศัพท์นี้มีการลงทะเบียนแล้ว กรุณาใช้หมายเลขอื่น';
          } else if (e.toString().contains('Connection error')) {
            errorMessage = 'ไม่สามารถเชื่อมต่อกับเซิร์ฟเวอร์ได้ กรุณาตรวจสอบการเชื่อมต่อ';
          }
          
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(errorMessage)),
          );
        }
      }
    }
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFFE5E7EB),
      body: SafeArea(
        child: Container(
          width: double.infinity,
          height: double.infinity,
          color: Colors.white,
          child: SingleChildScrollView(
            padding: EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header
                  Container(
                    width: double.infinity,
                    child: Text(
                      'สมัครสมาชิก (ผู้ใช้)',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1F2937),
                        fontFamily: 'Kanit',
                      ),
                    ),
                  ),
                  SizedBox(height: 24),
                  
                  // Phone Number Field
                  TextFormField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      hintText: 'หมายเลขโทรศัพท์',
                      filled: true,
                      fillColor: Color(0xFFF9FAFB),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: Color(0xFFD1D5DB)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: Color(0xFFD1D5DB)),
                      ),
                      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'กรุณากรอกหมายเลขโทรศัพท์';
                      }
                      if (value.length < 10) {
                        return 'กรุณากรอกหมายเลขโทรศัพท์ให้ถูกต้อง';
                      }
                      return null;
                    },
                  ),
                  SizedBox(height: 16),
                  
                  // Password Field
                  TextFormField(
                    controller: _passwordController,
                    obscureText: true,
                    decoration: InputDecoration(
                      hintText: 'รหัสผ่าน',
                      filled: true,
                      fillColor: Color(0xFFF9FAFB),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: Color(0xFFD1D5DB)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: Color(0xFFD1D5DB)),
                      ),
                      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'กรุณากรอกรหัสผ่าน';
                      }
                      if (value.length < 6) {
                        return 'รหัสผ่านต้องมีอย่างน้อย 6 ตัวอักษร';
                      }
                      return null;
                    },
                  ),
                  SizedBox(height: 16),
                  
                  // Name Field
                  TextFormField(
                    controller: _nameController,
                    decoration: InputDecoration(
                      hintText: 'ชื่อ-นามสกุล',
                      filled: true,
                      fillColor: Color(0xFFF9FAFB),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: Color(0xFFD1D5DB)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: Color(0xFFD1D5DB)),
                      ),
                      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'กรุณากรอกชื่อ-นามสกุล';
                      }
                      return null;
                    },
                  ),
                  SizedBox(height: 16),
                  
                  // Profile Image Upload (Required)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'รูปภาพโปรไฟล์',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              fontFamily: 'Kanit',
                            ),
                          ),
                          Text(
                            ' *',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: Colors.red,
                              fontFamily: 'Kanit',
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 4),
                      Container(
                        width: double.infinity,
                        height: 48,
                        decoration: BoxDecoration(
                          color: Color(0xFFF9FAFB),
                          border: Border.all(
                            color: _profileImage == null ? Colors.red.shade300 : Color(0xFFD1D5DB),
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: InkWell(
                          onTap: pickProfileImage,
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: EdgeInsets.symmetric(horizontal: 16),
                            child: Row(
                              children: [
                                Container(
                                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: Color(0xFFDEF7FF),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    'เลือกไฟล์',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF1D4ED8),
                                      fontFamily: 'Kanit',
                                    ),
                                  ),
                                ),
                                SizedBox(width: 16),
                                Expanded(
                                  child: Text(
                                    _profileImage == null ? 'ยังไม่ได้เลือกไฟล์ (บังคับ)' : _profileImage!.name,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: _profileImage == null ? Colors.red.shade400 : Color(0xFF6B7280),
                                      fontFamily: 'Kanit',
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 1,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (_profileImage == null)
                        Padding(
                          padding: EdgeInsets.only(top: 4, left: 12),
                          child: Text(
                            'กรุณาเลือกรูปภาพโปรไฟล์',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.red.shade600,
                              fontFamily: 'Kanit',
                            ),
                          ),
                        ),
                    ],
                  ),
                  SizedBox(height: 16),
                  
                  // Address Section
                  Container(
                    padding: EdgeInsets.only(top: 16),
                    decoration: BoxDecoration(
                      border: Border(
                        top: BorderSide(color: Color(0xFFD1D5DB)),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ที่อยู่สำหรับรับสินค้า',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            fontFamily: 'Kanit',
                          ),
                        ),
                        SizedBox(height: 8),
                        Container(
                          padding: EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Color(0xFFF9FAFB),
                            border: Border.all(color: Color(0xFFD1D5DB)),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            children: [
                              TextFormField(
                                controller: _addressController,
                                maxLines: 2,
                                decoration: InputDecoration(
                                  hintText: 'กรอกที่อยู่ หรือปักหมุดบนแผนที่',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    borderSide: BorderSide(color: Color(0xFFD1D5DB)),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    borderSide: BorderSide(color: Color(0xFFD1D5DB)),
                                  ),
                                  contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                  filled: true,
                                  fillColor: Colors.white,
                                ),
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return 'กรุณากรอกที่อยู่';
                                  }
                                  return null;
                                },
                              ),
                              SizedBox(height: 12),
                              ElevatedButton.icon(
                                onPressed: _selectLocationFromMap,
                                icon: Icon(Icons.map),
                                label: Text(_selectedAddress != null 
                                    ? 'เปลี่ยนตำแหน่ง' 
                                    : 'เลือกจากแผนที่'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.blue,
                                  foregroundColor: Colors.white,
                                  minimumSize: Size(double.infinity, 48),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                              if (_selectedAddress != null) ...[
                                SizedBox(height: 8),
                                Container(
                                  width: double.infinity,
                                  padding: EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.green[50],
                                    border: Border.all(color: Colors.green[200]!),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Icon(Icons.location_on, 
                                               color: Colors.green, size: 16),
                                          SizedBox(width: 4),
                                          Text('ตำแหน่งที่เลือก:',
                                               style: TextStyle(
                                                 fontWeight: FontWeight.bold,
                                                 color: Colors.green[800])),
                                        ],
                                      ),
                                      SizedBox(height: 4),
                                      Text(_selectedAddress!,
                                           style: TextStyle(fontSize: 14)),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: () {
                              print('Add another address');
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Color(0xFFE5E7EB),
                              foregroundColor: Color(0xFF374151),
                              elevation: 0,
                              padding: EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: Text(
                              '+ เพิ่มที่อยู่อื่น',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                fontFamily: 'Kanit',
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 24),
                  
                  // Register Button
                  Container(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _registerUser,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Color(0xFF3B82F6),
                        foregroundColor: Colors.white,
                        elevation: 2,
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: _isLoading
                          ? CircularProgressIndicator(
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            )
                          : Text(
                              'ลงทะเบียน',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                fontFamily: 'Kanit',
                              ),
                            ),
                    ),
                  ),
                  SizedBox(height: 16),
                  
                  // Login Link
                  Center(
                    child: TextButton(
                      onPressed: () {
                        Navigator.pop(context);
                      },
                      child: Text(
                        'มีบัญชีแล้ว? เข้าสู่ระบบ',
                        style: TextStyle(
                          fontSize: 14,
                          color: Color(0xFF3B82F6),
                          fontFamily: 'Kanit',
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}