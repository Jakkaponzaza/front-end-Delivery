import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:convert';
import 'package:latlong2/latlong.dart';
import 'package:delivery_app/services/auth_service.dart';
import 'package:delivery_app/widgets/map_picker_screen.dart';

class RiderRegisterScreen extends StatefulWidget {
  @override
  _RiderRegisterScreenState createState() => _RiderRegisterScreenState();
}

class _RiderRegisterScreenState extends State<RiderRegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();
  final _licensePlateController = TextEditingController();
  final _locationController = TextEditingController();
  PlatformFile? _profileImage;
  PlatformFile? _vehicleImage;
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
      }
    } catch (e) {
      print('Error picking profile image: $e');
    }
  }

  Future<void> pickVehicleImage() async {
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
            _vehicleImage = file;
          });
        }
      }
    } catch (e) {
      print('Error picking vehicle image: $e');
    }
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    _licensePlateController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  Future<void> _selectLocationFromMap() async {
    try {
      final result = await Navigator.push<Map<String, dynamic>>(
        context,
        MaterialPageRoute(
          builder: (context) => MapPickerScreen(
            title: 'เลือกพื้นที่ให้บริการ',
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
          _locationController.text = address;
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

  Future<void> _registerRider() async {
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

      // ตรวจสอบรูปภาพยานพาหนะ
      if (_vehicleImage == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('กรุณาเลือกรูปภาพยานพาหนะ'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      // ตรวจสอบพื้นที่ให้บริการ
      if (_selectedLocation == null || _locationController.text.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('กรุณาเลือกพื้นที่ให้บริการจากแผนที่'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      setState(() {
        _isLoading = true;
      });

      try {
        // Convert images to base64 if selected
        String? profileImageBase64;
        if (_profileImage != null && _profileImage!.bytes != null) {
          profileImageBase64 = 'data:image/jpeg;base64,${base64Encode(_profileImage!.bytes!)}';
        }

        String? vehicleImageBase64;
        if (_vehicleImage != null && _vehicleImage!.bytes != null) {
          vehicleImageBase64 = 'data:image/jpeg;base64,${base64Encode(_vehicleImage!.bytes!)}';
        }

        final authService = AuthService();
        final rider = await authService.registerRider(
          name: _nameController.text,
          phone: _phoneController.text,
          password: _passwordController.text,
          profileImage: profileImageBase64,
          vehicleImage: vehicleImageBase64,
          licensePlate: _licensePlateController.text,
          location: _locationController.text,
        );

        setState(() {
          _isLoading = false;
        });

        if (rider != null) {
          // Registration successful
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('ลงทะเบียนสำเร็จ')),
            );
            Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
          }
        }
      } catch (e) {
        setState(() {
          _isLoading = false;
        });
        
        if (mounted) {
          String errorMessage = 'เกิดข้อผิดพลาด กรุณาลองใหม่อีกครั้ง';
          
          // Check if it's a specific error we want to handle
          if (e.toString().contains('Rider with this phone already exists')) {
            errorMessage = 'หมายเลขโทรศัพท์นี้มีการลงทะเบียนแล้ว กรุณาใช้หมายเลขอื่น';
          } else if (e.toString().contains('User with this phone already exists')) {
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
                      'สมัครสมาชิก (ไรเดอร์)',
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
                  SizedBox(height: 12),
                  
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
                  SizedBox(height: 12),
                  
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
                  SizedBox(height: 12),
                  
                  // License Plate Field
                  TextFormField(
                    controller: _licensePlateController,
                    decoration: InputDecoration(
                      hintText: 'ทะเบียนรถ',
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
                        return 'กรุณากรอกทะเบียนรถ';
                      }
                      return null;
                    },
                  ),
                  SizedBox(height: 12),
                  
                  // Location Field
                  TextFormField(
                    controller: _locationController,
                    decoration: InputDecoration(
                      hintText: 'ที่อยู่/พื้นที่ให้บริการ',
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
                        return 'กรุณากรอกที่อยู่หรือพื้นที่ให้บริการ';
                      }
                      return null;
                    },
                  ),
                  SizedBox(height: 12),
                  
                  // Map Picker Button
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
                  SizedBox(height: 12),
                  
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
                          border: Border.all(color: Color(0xFFD1D5DB)),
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
                                    color: Color(0xFFDCFCE7),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    'เลือกไฟล์',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF15803D),
                                      fontFamily: 'Kanit',
                                    ),
                                  ),
                                ),
                                SizedBox(width: 16),
                                Expanded(
                                  child: Text(
                                    _profileImage == null ? 'ยังไม่ได้เลือกไฟล์' : _profileImage!.name,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: Color(0xFF6B7280),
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
                    ],
                  ),
                  SizedBox(height: 12),
                  
                  // Vehicle Image Upload (Required)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'รูปภาพยานพาหนะ',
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
                          border: Border.all(color: Color(0xFFD1D5DB)),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: InkWell(
                          onTap: pickVehicleImage,
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: EdgeInsets.symmetric(horizontal: 16),
                            child: Row(
                              children: [
                                Container(
                                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: Color(0xFFDCFCE7),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    'เลือกไฟล์',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF15803D),
                                      fontFamily: 'Kanit',
                                    ),
                                  ),
                                ),
                                SizedBox(width: 16),
                                Expanded(
                                  child: Text(
                                    _vehicleImage == null ? 'ยังไม่ได้เลือกไฟล์' : _vehicleImage!.name,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: Color(0xFF6B7280),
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
                    ],
                  ),
                  SizedBox(height: 12),
                  
                  // Register Button
                  Container(
                    padding: EdgeInsets.only(top: 12),
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _registerRider,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Color(0xFF10B981),
                        foregroundColor: Colors.white,
                        elevation: 2,
                        padding: EdgeInsets.symmetric(vertical: 12),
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
                  SizedBox(height: 12),
                  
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
                          color: Color(0xFF10B981),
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