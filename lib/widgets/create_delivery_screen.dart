import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:latlong2/latlong.dart';
import 'package:delivery_app/services/auth_service.dart';
import 'package:delivery_app/services/delivery_service.dart';
import 'package:delivery_app/services/api_service.dart';
import 'package:delivery_app/models/user.dart';
import 'package:delivery_app/models/address.dart';
import 'package:delivery_app/widgets/map_picker_screen.dart';
import 'package:delivery_app/widgets/map_view_widget.dart';

class CreateDeliveryScreen extends StatefulWidget {
  final AuthService authService;
  final DeliveryService deliveryService;

  const CreateDeliveryScreen({
    Key? key,
    required this.authService,
    required this.deliveryService,
  }) : super(key: key);

  @override
  _CreateDeliveryScreenState createState() => _CreateDeliveryScreenState();
}

class _CreateDeliveryScreenState extends State<CreateDeliveryScreen> {
  final _formKey = GlobalKey<FormState>();
  final _receiverPhoneController = TextEditingController();
  final _phoneSearchController = TextEditingController(); // เพิ่ม controller สำหรับค้นหา
  final _itemNameController = TextEditingController();
  final _itemDescriptionController = TextEditingController();
  
  Address? _selectedPickupAddress;
  Address? _selectedDeliveryAddress;
  String? _itemImage;
  PlatformFile? _selectedImageFile;
  bool _isLoading = false;
  bool _isSubmitting = false; // เพิ่ม loading state สำหรับปุ่มส่ง
  List<User> _allUsers = [];
  List<User> _filteredUsers = []; // เพิ่ม list สำหรับผลการค้นหา
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _loadCurrentUserAddresses();
    _loadAllUsers();
  }

  Future<void> _loadCurrentUserAddresses() async {
    if (widget.authService.currentUser != null) {
      try {
        // ใช้ API เดิมที่มีอยู่แล้ว
        final addresses = await ApiService.getUserAddresses(
          widget.authService.currentUser!['user_id'].toString()
        );
        
        if (addresses.isNotEmpty) {
          // แปลงข้อมูลที่อยู่
          final updatedAddresses = <Address>[];
          
          for (final addressData in addresses) {
            final address = Address(
              id: addressData['address_id']?.toString() ?? 'addr_${DateTime.now().millisecondsSinceEpoch}',
              label: 'ที่อยู่',
              street: addressData['address_text']?.toString() ?? '',
              city: '',
              postalCode: '',
              latitude: (addressData['latitude'] ?? 0).toDouble(),
              longitude: (addressData['longitude'] ?? 0).toDouble(),
            );
            updatedAddresses.add(address);
          }
          
          // อัปเดตข้อมูลผู้ใช้
          final currentUser = Map<String, dynamic>.from(widget.authService.currentUser!);
          currentUser['addresses'] = updatedAddresses.map((addr) => {
            'address_id': addr.id,
            'address_text': addr.street,
            'latitude': addr.latitude,
            'longitude': addr.longitude,
          }).toList();
          
          widget.authService.updateCurrentUser(currentUser);
          
          if (mounted) {
            setState(() {
              // ตั้งที่อยู่แรกเป็น default
              _selectedPickupAddress = updatedAddresses[0];
            });
          }
        } else {
          // ใช้ที่อยู่ที่มีอยู่แล้วใน AuthService
          final userAddresses = widget.authService.currentUser!['addresses'] as List?;
          
          if (userAddresses != null && userAddresses.isNotEmpty) {
            if (mounted) {
              setState(() {
                final firstAddr = userAddresses[0];
                _selectedPickupAddress = Address(
                  id: firstAddr['address_id']?.toString() ?? '1',
                  label: 'ที่อยู่หลัก',
                  street: firstAddr['address_text'] ?? '',
                  city: '',
                  postalCode: '',
                  latitude: firstAddr['latitude']?.toDouble() ?? 0.0,
                  longitude: firstAddr['longitude']?.toDouble() ?? 0.0,
                );
              });
            }
          } else {
            _createDefaultAddress();
          }
        }
      } catch (e) {
        // ใช้ที่อยู่ที่มีอยู่แล้วถ้าโหลดไม่ได้
        final userAddresses = widget.authService.currentUser!['addresses'] as List?;
        
        if (userAddresses != null && userAddresses.isNotEmpty) {
          if (mounted) {
            setState(() {
              final firstAddr = userAddresses[0];
              _selectedPickupAddress = Address(
                id: firstAddr['address_id']?.toString() ?? '1',
                label: 'ที่อยู่หลัก',
                street: firstAddr['address_text'] ?? '',
                city: '',
                postalCode: '',
                latitude: firstAddr['latitude']?.toDouble() ?? 0.0,
                longitude: firstAddr['longitude']?.toDouble() ?? 0.0,
              );
            });
          }
        } else {
          _createDefaultAddress();
        }
      }
    }
  }

  void _createDefaultAddress() {
    // สร้างที่อยู่เริ่มต้นถ้าไม่มี
    final defaultAddress = Address(
      id: 'default_${DateTime.now().millisecondsSinceEpoch}',
      label: 'ที่อยู่หลัก',
      street: 'กรุณาเพิ่มที่อยู่',
      city: 'เมือง',
      postalCode: '00000',
      latitude: 16.237254, // พิกัดเริ่มต้น (ขอนแก่น)
      longitude: 103.263416,
    );
    
    setState(() {
      _selectedPickupAddress = defaultAddress;
    });
    
    // อัปเดตข้อมูลผู้ใช้
    final currentUser = Map<String, dynamic>.from(widget.authService.currentUser!);
    currentUser['addresses'] = [{
      'address_id': defaultAddress.id,
      'address_text': defaultAddress.street,
      'latitude': defaultAddress.latitude,
      'longitude': defaultAddress.longitude,
    }];
    
    widget.authService.updateCurrentUser(currentUser);
  }

  Future<void> _loadAllUsers() async {
    try {
      // ใช้ API เดิมที่มีอยู่แล้ว
      final usersData = await ApiService.getAllUsers();
      
      final users = <User>[];
      final currentUserId = widget.authService.currentUser?['user_id']?.toString();
      
      for (final userData in usersData) {
        try {
          // ข้ามผู้ใช้ปัจจุบัน (ไม่แสดงในรายการผู้รับ)
          if (userData['user_id']?.toString() == currentUserId) {
            continue;
          }
          
          // ดึงที่อยู่ของผู้ใช้แต่ละคน
          final addresses = <Address>[];
          try {
            final userAddresses = await ApiService.getUserAddresses(
              userData['user_id']?.toString() ?? ''
            );
            
            for (final addressData in userAddresses) {
              final address = Address(
                id: addressData['address_id']?.toString() ?? 'addr_${DateTime.now().millisecondsSinceEpoch}',
                label: 'ที่อยู่',
                street: addressData['address_text']?.toString() ?? '',
                city: '',
                postalCode: '',
                latitude: (addressData['latitude'] ?? 0).toDouble(),
                longitude: (addressData['longitude'] ?? 0).toDouble(),
              );
              addresses.add(address);
            }
          } catch (e) {
            // Skip if error loading addresses
          }
          
          final user = User(
            id: userData['user_id']?.toString() ?? '',
            phoneNumber: userData['phone']?.toString() ?? '',
            password: '', // ไม่ส่งรหัสผ่านมา
            name: userData['username']?.toString() ?? '',
            profileImage: userData['profile_image']?.toString(),
            addresses: addresses,
          );
          
          users.add(user);
        } catch (e) {
          continue;
        }
      }
      
      setState(() {
        _allUsers = users;
        _filteredUsers = users; // เริ่มต้นแสดงทั้งหมด
      });
    } catch (e) {
      setState(() {
        _allUsers = [];
        _filteredUsers = [];
      });
    }
  }
  
  // ฟังก์ชันค้นหาผู้รับจากเบอร์โทร
  void _filterUsersByPhone(String query) {
    setState(() {
      if (query.isEmpty) {
        _filteredUsers = _allUsers;
      } else {
        _filteredUsers = _allUsers.where((user) {
          return user.phoneNumber.contains(query);
        }).toList();
      }
    });
  }

  Future<void> pickItemImage() async {
    try {
      // แสดง dialog เลือกแหล่งที่มาของรูปภาพ
      final ImageSource? source = await showDialog<ImageSource>(
        context: context,
        builder: (BuildContext context) {
          return AlertDialog(
            title: Text('ถ่ายรูปสินค้า'),
            content: Text('กรุณาถ่ายรูปสินค้าที่ต้องการส่ง'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(ImageSource.camera),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.camera_alt),
                    SizedBox(width: 8),
                    Text('ถ่ายรูป'),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(ImageSource.gallery),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.photo_library),
                    SizedBox(width: 8),
                    Text('เลือกจากแกลเลอรี่'),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text('ยกเลิก'),
              ),
            ],
          );
        },
      );

      if (source == null) return;

      final XFile? image = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 80,
      );

      if (image == null) return;

      // แปลงรูปภาพเป็น base64
      final File imageFile = File(image.path);
      final List<int> imageBytes = await imageFile.readAsBytes();
      final String base64Image = base64Encode(imageBytes);
      
      setState(() {
        _itemImage = 'data:image/jpeg;base64,$base64Image';
        // สร้าง PlatformFile จำลองเพื่อความเข้ากันได้
        _selectedImageFile = PlatformFile(
          name: 'item_image.jpg',
          size: imageBytes.length,
          bytes: Uint8List.fromList(imageBytes), // แปลง List<int> เป็น Uint8List
        );
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('ถ่ายรูปสินค้าสำเร็จ'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('ไม่สามารถถ่ายรูปได้: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  void dispose() {
    _receiverPhoneController.dispose();
    _itemNameController.dispose();
    _itemDescriptionController.dispose();
    super.dispose();
  }

  Future<void> _submitDelivery() async {
    if (_formKey.currentState!.validate()) {
      if (_selectedPickupAddress == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('กรุณาเลือกที่อยู่รับสินค้า')),
        );
        return;
      }
      
      if (_selectedDeliveryAddress == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('กรุณาเลือกที่อยู่ส่งสินค้า')),
        );
        return;
      }

      setState(() {
        _isSubmitting = true;
      });

      try {
        final delivery = await widget.deliveryService.createDelivery(
          senderId: widget.authService.currentUser!['username'], // ใช้ username แทน id
          receiverPhoneNumber: _receiverPhoneController.text,
          pickupAddress: _selectedPickupAddress!,
          deliveryAddress: _selectedDeliveryAddress!,
          itemName: _itemNameController.text,
          itemDescription: _itemDescriptionController.text,
          itemImage: _itemImage,
        );

        // แสดงข้อความสำเร็จพร้อมรายละเอียด
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white),
                SizedBox(width: 8),
                Expanded(
                  child: Text('สร้างรายการจัดส่ง "${_itemNameController.text}" สำเร็จ'),
                ),
              ],
            ),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 3),
          ),
        );
        
        // Return true to indicate successful creation
        Navigator.pop(context, true);
      } catch (e) {
        // แสดงข้อความข้อผิดพลาดที่ชัดเจน
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(Icons.error, color: Colors.white),
                SizedBox(width: 8),
                Expanded(
                  child: Text('ไม่สามารถสร้างรายการจัดส่งได้: ${e.toString()}'),
                ),
              ],
            ),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 5),
            action: SnackBarAction(
              label: 'ลองใหม่',
              textColor: Colors.white,
              onPressed: () {
                _submitDelivery();
              },
            ),
          ),
        );
      } finally {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  void _selectPickupAddress() {
    if (widget.authService.currentUser == null) return;
    
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext context) {
        return Container(
          padding: EdgeInsets.all(16),
          height: MediaQuery.of(context).size.height * 0.6,
          child: Column(
            children: [
              Row(
                children: [
                  Icon(Icons.home, color: Colors.blue),
                  SizedBox(width: 8),
                  Text(
                    'เลือกที่อยู่รับสินค้า (ของคุณ)',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              SizedBox(height: 16),
              Expanded(
                child: Builder(
                  builder: (context) {
                    final userAddresses = widget.authService.currentUser!['addresses'] as List?;
                    return ListView(
                      children: [
                        if (userAddresses == null || userAddresses.isEmpty)
                          Container(
                        padding: EdgeInsets.all(16),
                        margin: EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.orange[50],
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.orange[200]!),
                        ),
                        child: Column(
                          children: [
                            Icon(Icons.location_off, color: Colors.orange, size: 48),
                            SizedBox(height: 8),
                            Text(
                              'คุณยังไม่มีที่อยู่ในระบบ',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                            Text(
                              'กรุณาเพิ่มที่อยู่ของคุณก่อนสร้างรายการจัดส่ง',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.grey[600]),
                            ),
                          ],
                        ),
                          )
                        else
                          ...(userAddresses?.map((addressData) {
                        final address = Address(
                          id: addressData['address_id']?.toString() ?? '',
                          label: 'ที่อยู่',
                          street: addressData['address_text'] ?? '',
                          city: '',
                          postalCode: '',
                          latitude: addressData['latitude']?.toDouble() ?? 0.0,
                          longitude: addressData['longitude']?.toDouble() ?? 0.0,
                        );
                        return Card(
                          margin: EdgeInsets.symmetric(vertical: 4),
                          elevation: _selectedPickupAddress?.id == address.id ? 4 : 1,
                          child: ListTile(
                            leading: Icon(
                              Icons.location_on, 
                              color: _selectedPickupAddress?.id == address.id ? Colors.green : Colors.blue
                            ),
                            title: Text(
                              address.label,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: _selectedPickupAddress?.id == address.id ? Colors.green : Colors.black,
                              ),
                            ),
                            subtitle: Text(
                              address.street.isNotEmpty ? address.street : 'ไม่มีข้อมูลที่อยู่',
                              style: TextStyle(
                                color: _selectedPickupAddress?.id == address.id ? Colors.green[700] : Colors.grey[600],
                              ),
                            ),
                            trailing: _selectedPickupAddress?.id == address.id 
                                ? Icon(Icons.check_circle, color: Colors.green)
                                : Icon(Icons.arrow_forward_ios, color: Colors.grey),
                            onTap: () {
                              setState(() {
                                _selectedPickupAddress = address;
                              });
                              Navigator.pop(context);
                            },
                          ),
                        );
                          }).toList() ?? []),
                      ],
                    );
                  },
                ),
              ),

            ],
          ),
        );
      },
    );
  }

  void _selectDeliveryAddress() {
    // รีเซ็ตการค้นหา
    _phoneSearchController.clear();
    _filteredUsers = _allUsers;
    
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Container(
              padding: EdgeInsets.all(16),
              height: MediaQuery.of(context).size.height * 0.8,
              child: Column(
                children: [
                  Row(
                    children: [
                      Icon(Icons.person_pin_circle, color: Colors.orange),
                      SizedBox(width: 8),
                      Text(
                        'เลือกที่อยู่ผู้รับ',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  SizedBox(height: 12),
                  
                  // ช่องค้นหาเบอร์โทร
                  TextField(
                    controller: _phoneSearchController,
                    decoration: InputDecoration(
                      hintText: 'ค้นหาจากเบอร์โทรศัพท์...',
                      prefixIcon: Icon(Icons.search, color: Colors.orange),
                      suffixIcon: _phoneSearchController.text.isNotEmpty
                          ? IconButton(
                              icon: Icon(Icons.clear),
                              onPressed: () {
                                setModalState(() {
                                  _phoneSearchController.clear();
                                  _filterUsersByPhone('');
                                });
                              },
                            )
                          : null,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      filled: true,
                      fillColor: Colors.grey[100],
                    ),
                    keyboardType: TextInputType.phone,
                    onChanged: (value) {
                      setModalState(() {
                        _filterUsersByPhone(value);
                      });
                    },
                  ),
                  SizedBox(height: 8),
                  
                  Container(
                    padding: EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.blue[50],
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.info, color: Colors.blue, size: 16),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'พบผู้ใช้ ${_filteredUsers.length} คน',
                            style: TextStyle(color: Colors.blue[800], fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 16),
                  Expanded(
                    child: _filteredUsers.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.search_off, size: 64, color: Colors.grey),
                              SizedBox(height: 16),
                              Text(
                                _phoneSearchController.text.isEmpty 
                                    ? 'ไม่พบผู้ใช้อื่นในระบบ'
                                    : 'ไม่พบผู้ใช้ที่ค้นหา',
                                style: TextStyle(fontSize: 18, color: Colors.grey),
                              ),
                              SizedBox(height: 8),
                              Text(
                                _phoneSearchController.text.isEmpty
                                    ? 'กรุณาเพิ่มผู้ใช้ใหม่ในระบบ'
                                    : 'ลองค้นหาด้วยเบอร์โทรอื่น',
                                style: TextStyle(color: Colors.grey[600]),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          itemCount: _filteredUsers.length,
                          itemBuilder: (context, index) {
                            final user = _filteredUsers[index];
                            return Card(
                            margin: EdgeInsets.symmetric(vertical: 8),
                            elevation: 2,
                            child: Container(
                              padding: EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // ข้อมูลผู้ใช้
                                  Container(
                                    padding: EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: Colors.blue[50],
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      children: [
                                        CircleAvatar(
                                          backgroundColor: Colors.blue,
                                          child: Text(
                                            user.name.isNotEmpty ? user.name[0].toUpperCase() : 'U',
                                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                          ),
                                        ),
                                        SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                user.name,
                                                style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 16,
                                                ),
                                              ),
                                              Text(
                                                user.phoneNumber,
                                                style: TextStyle(
                                                  color: Colors.grey[600],
                                                  fontSize: 14,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(height: 8),
                                  // ที่อยู่ทั้งหมดของผู้ใช้
                                  if (user.addresses.isEmpty)
                                    Padding(
                                      padding: EdgeInsets.all(8),
                                      child: Text(
                                        'ผู้ใช้นี้ยังไม่มีที่อยู่ในระบบ',
                                        style: TextStyle(color: Colors.grey, fontStyle: FontStyle.italic),
                                      ),
                                    )
                                  else
                                    ...user.addresses.asMap().entries.map((entry) {
                                      final index = entry.key;
                                      final address = entry.value;
                                      final isDefault = index == 0; // ที่อยู่แรกเป็น default
                                      
                                      return Container(
                                        margin: EdgeInsets.symmetric(vertical: 2),
                                        decoration: BoxDecoration(
                                          border: isDefault ? Border.all(color: Colors.blue, width: 1) : null,
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: ListTile(
                                          leading: Icon(
                                            Icons.location_on, 
                                            color: isDefault ? Colors.blue : Colors.red, 
                                            size: 20
                                          ),
                                          title: Row(
                                            children: [
                                              Text(
                                                address.label,
                                                style: TextStyle(fontWeight: FontWeight.w500),
                                              ),
                                              if (isDefault) ...[
                                                SizedBox(width: 8),
                                                Container(
                                                  padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: Colors.blue,
                                                    borderRadius: BorderRadius.circular(10),
                                                  ),
                                                  child: Text(
                                                    'เดิม',
                                                    style: TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 10,
                                                      fontWeight: FontWeight.bold,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                          subtitle: Text(
                                            address.street.isNotEmpty ? address.street : 'ไม่มีข้อมูลที่อยู่',
                                            style: TextStyle(fontSize: 13),
                                          ),
                                          trailing: _selectedDeliveryAddress?.id == address.id
                                              ? Icon(Icons.check_circle, color: Colors.green)
                                              : Icon(Icons.arrow_forward_ios, size: 16),
                                          onTap: () {
                                            setState(() {
                                              _selectedDeliveryAddress = address;
                                              _receiverPhoneController.text = user.phoneNumber;
                                            });
                                            Navigator.pop(context);
                                          },
                                        ),
                                      );
                                    }).toList() ?? []
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showAddNewPickupAddressDialog() {
    final addressController = TextEditingController();
    bool _isSubmitting = false;
    
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: Row(
                children: [
                  Icon(Icons.add_location, color: Colors.green),
                  SizedBox(width: 8),
                  Text('เพิ่มที่อยู่ใหม่'),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: addressController,
                      decoration: InputDecoration(
                        labelText: 'ที่อยู่',
                        hintText: 'เช่น 123 ถนนสุขุมวิท แขวงคลองเตย...',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.home),
                      ),
                      maxLines: 3,
                    ),
                    SizedBox(height: 12),
                    Container(
                      padding: EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.blue[50],
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.info, color: Colors.blue, size: 20),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'กรอกที่อยู่ให้ครบถ้วน เพื่อให้ไรเดอร์หาได้ง่าย',
                              style: TextStyle(fontSize: 12, color: Colors.blue[800]),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_isSubmitting) ...[
                      SizedBox(height: 16),
                      CircularProgressIndicator(),
                      SizedBox(height: 8),
                      Text('กำลังบันทึกที่อยู่...'),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: _isSubmitting ? null : () => Navigator.pop(context),
                  child: Text('ยกเลิก'),
                ),
                ElevatedButton.icon(
                  onPressed: _isSubmitting ? null : () async {
                    if (addressController.text.trim().isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('กรุณากรอกที่อยู่'),
                          backgroundColor: Colors.orange,
                        ),
                      );
                      return;
                    }

                    setState(() {
                      _isSubmitting = true;
                    });

                    try {
                      // เปิดแผนที่ให้เลือกตำแหน่ง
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
                        
                        // บันทึกลงฐานข้อมูล
                        final userId = widget.authService.currentUser!['user_id'].toString();
                        final addResult = await ApiService.addUserAddress(
                          userId: userId,
                          addressText: addressController.text.trim(),
                          latitude: position.latitude,
                          longitude: position.longitude,
                        );

                        if (addResult != null && addResult['error'] != true) {
                          final addressId = addResult['address']?['address_id']?.toString() ?? 
                                           addResult['address_id']?.toString() ?? 
                                           'addr_${DateTime.now().millisecondsSinceEpoch}';

                          final newAddress = Address(
                            id: addressId,
                            label: 'ที่อยู่',
                            street: addressController.text.trim(),
                            city: '',
                            postalCode: '',
                            latitude: position.latitude,
                            longitude: position.longitude,
                          );

                          // อัปเดต state ของหน้าหลัก
                          this.setState(() {
                            _selectedPickupAddress = newAddress;
                          });

                          // รีโหลดที่อยู่ทั้งหมด
                          await _loadCurrentUserAddresses();

                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('เพิ่มที่อยู่สำเร็จ'),
                              backgroundColor: Colors.green,
                            ),
                          );
                        } else {
                          throw Exception(addResult?['message'] ?? 'ไม่สามารถบันทึกที่อยู่ได้');
                        }
                      } else {
                        setState(() {
                          _isSubmitting = false;
                        });
                      }
                    } catch (e) {
                      setState(() {
                        _isSubmitting = false;
                      });
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('เกิดข้อผิดพลาด: $e'),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  },
                  icon: Icon(Icons.check),
                  label: Text('เพิ่มที่อยู่'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showAddNewDeliveryAddressDialog() {
    final addressController = TextEditingController();
    String? selectedReceiverId;
    String? selectedReceiverName;
    String? selectedReceiverPhone;
    bool _isSubmitting = false;
    
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: Row(
                children: [
                  Icon(Icons.add_location, color: Colors.orange),
                  SizedBox(width: 8),
                  Text('เพิ่มที่อยู่ผู้รับใหม่'),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // เลือกผู้รับ
                    Container(
                      padding: EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey[300]!),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'เลือกผู้รับ',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          SizedBox(height: 8),
                          DropdownButtonFormField<String>(
                            value: selectedReceiverId,
                            decoration: InputDecoration(
                              border: OutlineInputBorder(),
                              prefixIcon: Icon(Icons.person),
                              hintText: 'เลือกผู้รับ',
                            ),
                            items: _allUsers.map((user) {
                              return DropdownMenuItem<String>(
                                value: user.id,
                                child: Text('${user.name} (${user.phoneNumber})'),
                              );
                            }).toList(),
                            onChanged: (value) {
                              setState(() {
                                selectedReceiverId = value;
                                final user = _allUsers.firstWhere((u) => u.id == value);
                                selectedReceiverName = user.name;
                                selectedReceiverPhone = user.phoneNumber;
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 16),
                    // กรอกที่อยู่
                    TextField(
                      controller: addressController,
                      decoration: InputDecoration(
                        labelText: 'ที่อยู่ผู้รับ',
                        hintText: 'เช่น 123 ถนนสุขุมวิท แขวงคลองเตย...',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.home),
                      ),
                      maxLines: 3,
                      enabled: selectedReceiverId != null,
                    ),
                    SizedBox(height: 12),
                    Container(
                      padding: EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.blue[50],
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.info, color: Colors.blue, size: 20),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'เลือกผู้รับก่อน แล้วกรอกที่อยู่ใหม่ให้เขา',
                              style: TextStyle(fontSize: 12, color: Colors.blue[800]),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_isSubmitting) ...[
                      SizedBox(height: 16),
                      CircularProgressIndicator(),
                      SizedBox(height: 8),
                      Text('กำลังบันทึกที่อยู่...'),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: _isSubmitting ? null : () => Navigator.pop(context),
                  child: Text('ยกเลิก'),
                ),
                ElevatedButton.icon(
                  onPressed: (_isSubmitting || selectedReceiverId == null) ? null : () async {
                    if (addressController.text.trim().isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('กรุณากรอกที่อยู่'),
                          backgroundColor: Colors.orange,
                        ),
                      );
                      return;
                    }

                    setState(() {
                      _isSubmitting = true;
                    });

                    try {
                      // เปิดแผนที่ให้เลือกตำแหน่ง
                      final result = await Navigator.push<Map<String, dynamic>>(
                        context,
                        MaterialPageRoute(
                          builder: (context) => MapPickerScreen(
                            title: 'เลือกตำแหน่งที่อยู่ผู้รับ',
                          ),
                        ),
                      );

                      if (result != null) {
                        final position = result['position'] as LatLng;
                        
                        // บันทึกลงฐานข้อมูลของผู้รับ
                        final addResult = await ApiService.addUserAddress(
                          userId: selectedReceiverId!,
                          addressText: addressController.text.trim(),
                          latitude: position.latitude,
                          longitude: position.longitude,
                        );

                        if (addResult != null && addResult['error'] != true) {
                          final addressId = addResult['address']?['address_id']?.toString() ?? 
                                           addResult['address_id']?.toString() ?? 
                                           'addr_${DateTime.now().millisecondsSinceEpoch}';

                          final newAddress = Address(
                            id: addressId,
                            label: 'ที่อยู่',
                            street: addressController.text.trim(),
                            city: '',
                            postalCode: '',
                            latitude: position.latitude,
                            longitude: position.longitude,
                          );

                          // อัปเดต state ของหน้าหลัก
                          this.setState(() {
                            _selectedDeliveryAddress = newAddress;
                            _receiverPhoneController.text = selectedReceiverPhone!;
                          });

                          // รีโหลดรายชื่อผู้ใช้
                          await _loadAllUsers();

                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('เพิ่มที่อยู่ผู้รับสำเร็จ'),
                              backgroundColor: Colors.green,
                            ),
                          );
                        } else {
                          throw Exception(addResult?['message'] ?? 'ไม่สามารถบันทึกที่อยู่ได้');
                        }
                      } else {
                        setState(() {
                          _isSubmitting = false;
                        });
                      }
                    } catch (e) {
                      setState(() {
                        _isSubmitting = false;
                      });
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('เกิดข้อผิดพลาด: $e'),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  },
                  icon: Icon(Icons.check),
                  label: Text('เพิ่มที่อยู่'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange,
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// เลือกที่อยู่รับสินค้าจากแผนที่
  Future<void> _selectPickupFromMap() async {
    try {
      final result = await Navigator.push<Map<String, dynamic>>(
        context,
        MaterialPageRoute(
          builder: (context) => MapPickerScreen(
            title: 'เลือกที่อยู่รับสินค้า',
            initialPosition: _selectedPickupAddress != null
                ? LatLng(_selectedPickupAddress!.latitude, _selectedPickupAddress!.longitude)
                : null,
          ),
        ),
      );

      if (result != null) {
        final position = result['position'] as LatLng;
        final address = result['address'] as String;

        // แสดง loading
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => Center(
            child: CircularProgressIndicator(),
          ),
        );

        // บันทึกที่อยู่ลงฐานข้อมูลก่อน (ของผู้ส่ง)
        final userId = widget.authService.currentUser!['user_id'].toString();
        final addResult = await ApiService.addUserAddress(
          userId: userId,
          addressText: address,
          latitude: position.latitude,
          longitude: position.longitude,
        );

        // ปิด loading
        Navigator.pop(context);

        if (addResult != null && addResult['error'] != true) {
          // ใช้ address_id ที่ได้จากการบันทึก
          final addressId = addResult['address']?['address_id']?.toString() ?? 
                           addResult['address_id']?.toString() ?? 
                           'addr_${DateTime.now().millisecondsSinceEpoch}';

          final newAddress = Address(
            id: addressId,
            label: 'ตำแหน่งจากแผนที่',
            street: address,
            city: '',
            postalCode: '',
            latitude: position.latitude,
            longitude: position.longitude,
          );

          setState(() {
            _selectedPickupAddress = newAddress;
          });

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('เลือกที่อยู่รับสินค้าจากแผนที่สำเร็จ'),
              backgroundColor: Colors.green,
            ),
          );
        } else {
          throw Exception(addResult?['message'] ?? 'ไม่สามารถบันทึกที่อยู่ได้');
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

  /// เลือกที่อยู่ส่งสินค้าจากแผนที่
  Future<void> _selectDeliveryFromMap() async {
    try {
      // ต้องเลือกผู้รับก่อน
      if (_receiverPhoneController.text.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('กรุณาเลือกผู้รับก่อน'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }

      // หา user_id ของผู้รับ
      String? receiverId;
      try {
        final users = await ApiService.getAllUsers();
        final receiver = users.firstWhere(
          (user) => user['phone'] == _receiverPhoneController.text,
          orElse: () => <String, dynamic>{},
        );
        receiverId = receiver['user_id']?.toString();
      } catch (e) {
        // Error finding receiver
      }

      if (receiverId == null || receiverId.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('ไม่พบข้อมูลผู้รับ'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      final result = await Navigator.push<Map<String, dynamic>>(
        context,
        MaterialPageRoute(
          builder: (context) => MapPickerScreen(
            title: 'เลือกที่อยู่ส่งสินค้า',
            initialPosition: _selectedDeliveryAddress != null
                ? LatLng(_selectedDeliveryAddress!.latitude, _selectedDeliveryAddress!.longitude)
                : null,
          ),
        ),
      );

      if (result != null) {
        final position = result['position'] as LatLng;
        final address = result['address'] as String;

        // แสดง loading
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => Center(
            child: CircularProgressIndicator(),
          ),
        );

        // บันทึกที่อยู่ลงฐานข้อมูลก่อน
        final addResult = await ApiService.addUserAddress(
          userId: receiverId,
          addressText: address,
          latitude: position.latitude,
          longitude: position.longitude,
        );

        // ปิด loading
        Navigator.pop(context);

        if (addResult != null && addResult['error'] != true) {
          // ใช้ address_id ที่ได้จากการบันทึก
          final addressId = addResult['address']?['address_id']?.toString() ?? 
                           addResult['address_id']?.toString() ?? 
                           'addr_${DateTime.now().millisecondsSinceEpoch}';

          final newAddress = Address(
            id: addressId,
            label: 'ตำแหน่งจากแผนที่',
            street: address,
            city: '',
            postalCode: '',
            latitude: position.latitude,
            longitude: position.longitude,
          );

          setState(() {
            _selectedDeliveryAddress = newAddress;
          });

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('เลือกที่อยู่ส่งสินค้าจากแผนที่สำเร็จ'),
              backgroundColor: Colors.green,
            ),
          );
        } else {
          throw Exception(addResult?['message'] ?? 'ไม่สามารถบันทึกที่อยู่ได้');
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('สร้างรายการจัดส่ง'),
        centerTitle: true,
        leading: IconButton(
          icon: Icon(Icons.arrow_back),
          onPressed: () {
            // กลับไปหน้าหลักแทนที่จะ pop
            Navigator.pushNamedAndRemoveUntil(
              context, 
              '/user-home', 
              (route) => false,
            );
          },
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              // Receiver phone number
              TextFormField(
                controller: _receiverPhoneController,
                decoration: InputDecoration(
                  labelText: 'หมายเลขโทรศัพท์ผู้รับ',
                  border: OutlineInputBorder(),
                  prefixText: '+66 ',
                ),
                keyboardType: TextInputType.phone,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'กรุณากรอกหมายเลขโทรศัพท์ผู้รับ';
                  }
                  if (value.length < 9 || value.length > 10) {
                    return 'หมายเลขโทรศัพท์ต้องมี 9-10 หลัก';
                  }
                  if (!RegExp(r'^[0-9]+$').hasMatch(value)) {
                    return 'หมายเลขโทรศัพท์ต้องเป็นตัวเลขเท่านั้น';
                  }
                  return null;
                },
              ),
              SizedBox(height: 16),
              
              // Pickup address
              Card(
                elevation: 2,
                child: ListTile(
                  leading: Icon(Icons.home, color: Colors.blue),
                  title: Text(
                    'ที่อยู่รับสินค้า',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: _selectedPickupAddress != null
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _selectedPickupAddress!.street.isNotEmpty 
                                  ? _selectedPickupAddress!.street 
                                  : 'ไม่มีข้อมูลที่อยู่',
                              style: TextStyle(color: Colors.green[700]),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'แตะเพื่อเปลี่ยนที่อยู่',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey[600],
                              ),
                            ),
                          ],
                        )
                      : Text(
                          'เลือกที่อยู่รับสินค้า',
                          style: TextStyle(color: Colors.red[600]),
                        ),
                  trailing: Icon(
                    _selectedPickupAddress != null 
                        ? Icons.check_circle 
                        : Icons.arrow_forward_ios,
                    color: _selectedPickupAddress != null 
                        ? Colors.green 
                        : Colors.grey,
                  ),
                  onTap: _selectPickupAddress,
                ),
              ),
              
              // Show map preview if both addresses are selected
              if (_selectedPickupAddress != null && _selectedDeliveryAddress != null) ...[
                SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: EdgeInsets.all(8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ตัวอย่างเส้นทาง',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        SizedBox(height: 8),
                        MapViewWidget(
                          height: 150,
                          pickupLocation: LatLng(
                            _selectedPickupAddress!.latitude,
                            _selectedPickupAddress!.longitude,
                          ),
                          deliveryLocation: LatLng(
                            _selectedDeliveryAddress!.latitude,
                            _selectedDeliveryAddress!.longitude,
                          ),
                          pickupAddress: _selectedPickupAddress!.street,
                          deliveryAddress: _selectedDeliveryAddress!.street,
                          showRoute: true,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              SizedBox(height: 16),
              
              // Delivery address
              Card(
                elevation: 2,
                child: ListTile(
                  leading: Icon(Icons.person_pin_circle, color: Colors.orange),
                  title: Text(
                    'ที่อยู่ส่งสินค้า',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: _selectedDeliveryAddress != null
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${_selectedDeliveryAddress!.label}: ${_selectedDeliveryAddress!.street}',
                              style: TextStyle(color: Colors.green[700]),
                            ),
                            if (_selectedDeliveryAddress!.city.isNotEmpty)
                              Text(
                                _selectedDeliveryAddress!.city,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey[600],
                                ),
                              ),
                            SizedBox(height: 4),
                            Text(
                              'แตะเพื่อเปลี่ยนที่อยู่',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey[600],
                              ),
                            ),
                          ],
                        )
                      : Text(
                          'เลือกที่อยู่ส่งสินค้า',
                          style: TextStyle(color: Colors.red[600]),
                        ),
                  trailing: Icon(
                    _selectedDeliveryAddress != null 
                        ? Icons.check_circle 
                        : Icons.arrow_forward_ios,
                    color: _selectedDeliveryAddress != null 
                        ? Colors.green 
                        : Colors.grey,
                  ),
                  onTap: _selectDeliveryAddress,
                ),
              ),
              SizedBox(height: 16),
              
              // Item name
              TextFormField(
                controller: _itemNameController,
                decoration: InputDecoration(
                  labelText: 'ชื่อสินค้า',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'กรุณากรอกชื่อสินค้า';
                  }
                  if (value.length < 2) {
                    return 'ชื่อสินค้าต้องมีอย่างน้อย 2 ตัวอักษร';
                  }
                  if (value.length > 100) {
                    return 'ชื่อสินค้าต้องไม่เกิน 100 ตัวอักษร';
                  }
                  return null;
                },
              ),
              SizedBox(height: 16),
              
              // Item description
              TextFormField(
                controller: _itemDescriptionController,
                decoration: InputDecoration(
                  labelText: 'รายละเอียดสินค้า',
                  border: OutlineInputBorder(),
                  helperText: 'อธิบายรายละเอียดสินค้าให้ชัดเจน (5-500 ตัวอักษร)',
                  counterText: '${_itemDescriptionController.text.length}/500',
                ),
                maxLines: 3,
                maxLength: 500,
                onChanged: (value) {
                  setState(() {}); // อัปเดตตัวนับ
                },
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'กรุณากรอกรายละเอียดสินค้า';
                  }
                  if (value.length < 5) {
                    return 'รายละเอียดสินค้าต้องมีอย่างน้อย 5 ตัวอักษร';
                  }
                  if (value.length > 500) {
                    return 'รายละเอียดสินค้าต้องไม่เกิน 500 ตัวอักษร';
                  }
                  return null;
                },
              ),
              SizedBox(height: 16),
              
              // Item image
              Card(
                child: ListTile(
                  title: Text('รูปภาพสินค้า'),
                  subtitle: _selectedImageFile != null
                      ? Text('ถ่ายรูปแล้ว: ${_selectedImageFile!.name}')
                      : Text('ถ่ายรูปสินค้า (ไม่บังคับ)'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_selectedImageFile != null)
                        IconButton(
                          icon: Icon(Icons.clear, color: Colors.red),
                          onPressed: () {
                            setState(() {
                              _selectedImageFile = null;
                              _itemImage = null;
                            });
                          },
                        ),
                      Icon(Icons.camera_alt),
                    ],
                  ),
                  onTap: pickItemImage,
                ),
              ),
              SizedBox(height: 32),
              
              // Submit button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _submitDelivery,
                  style: ElevatedButton.styleFrom(
                    padding: EdgeInsets.all(16),
                    backgroundColor: _isSubmitting ? Colors.grey : Colors.blue,
                  ),
                  child: _isSubmitting
                      ? Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            ),
                            SizedBox(width: 12),
                            Text(
                              'กำลังสร้างรายการ...',
                              style: TextStyle(fontSize: 16, color: Colors.white),
                            ),
                          ],
                        )
                      : Text(
                          'สร้างรายการจัดส่ง',
                          style: TextStyle(fontSize: 16, color: Colors.white),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // เพิ่มผู้รับใหม่หรือเพิ่มที่อยู่ให้ผู้รับเดิม
  Future<void> _addNewReceiverWithAddress({
    required String name,
    required String phone,
    required String label,
    required String street,
    required String city,
    required String postalCode,
  }) async {
    try {
      // ตรวจสอบว่ามีผู้ใช้เบอร์นี้อยู่แล้วหรือไม่
      final existingUser = _allUsers.firstWhere(
        (user) => user.phoneNumber == phone,
        orElse: () => User(
          id: '',
          name: '',
          phoneNumber: '',
          password: '', // เพิ่ม password ที่จำเป็น
          addresses: [],
        ),
      );

      final newAddress = Address(
        id: 'addr_delivery_${DateTime.now().millisecondsSinceEpoch}',
        label: label,
        street: street,
        city: city,
        postalCode: postalCode,
        latitude: 13.7267, // ค่าเริ่มต้น
        longitude: 100.5421, // ค่าเริ่มต้น
      );

      if (existingUser.id.isNotEmpty) {
        // ผู้ใช้มีอยู่แล้ว - เพิ่มที่อยู่ใหม่
        setState(() {
          existingUser.addresses.add(newAddress);
          _selectedDeliveryAddress = newAddress;
          _receiverPhoneController.text = phone;
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('เพิ่มที่อยู่ใหม่ให้ $name สำเร็จ')),
        );
      } else {
        // ผู้ใช้ใหม่ - สร้างผู้ใช้และที่อยู่
        final newUser = User(
          id: 'user_${DateTime.now().millisecondsSinceEpoch}',
          name: name,
          phoneNumber: phone,
          password: '', // เพิ่ม password ที่จำเป็น
          addresses: [newAddress],
        );
        
        setState(() {
          _allUsers.add(newUser);
          _selectedDeliveryAddress = newAddress;
          _receiverPhoneController.text = phone;
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('เพิ่มผู้รับใหม่ $name สำเร็จ')),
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
}