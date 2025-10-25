import 'package:flutter/material.dart';
import 'package:delivery_app/services/auth_service.dart';
import '../services/api_service.dart';

class RiderHistoryScreen extends StatefulWidget {
  final String riderId;
  
  const RiderHistoryScreen({
    Key? key,
    required this.riderId,
  }) : super(key: key);

  @override
  State<RiderHistoryScreen> createState() => _RiderHistoryScreenState();
}

class _RiderHistoryScreenState extends State<RiderHistoryScreen> {
  List<Map<String, dynamic>> _historyDeliveries = [];
  List<Map<String, dynamic>> _filteredHistory = [];
  bool _isLoading = true;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadRiderHistory();
  }

  Future<void> _loadRiderHistory() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // ใช้ API สำหรับประวัติที่ส่งเสร็จแล้ว
      final history = await ApiService.getRiderHistory(widget.riderId);
      
      setState(() {
        _historyDeliveries = history;
        _filteredHistory = history;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ไม่สามารถโหลดประวัติการส่ง: $e')),
      );
    }
  }

  void _filterHistory(String query) {
    setState(() {
      if (query.isEmpty) {
        _filteredHistory = _historyDeliveries;
      } else {
        _filteredHistory = _historyDeliveries.where((delivery) {
          final parcel = delivery['parcels'];
          
          // แยกข้อมูลสินค้าเพื่อค้นหา
          String itemName = parcel?['item_name']?.toString() ?? '';
          String itemDetails = '';
          
          if (itemName.isEmpty && parcel?['description'] != null) {
            final parsed = _parseItemInfo(parcel!['description'].toString());
            itemName = parsed['name'] ?? '';
            itemDetails = parsed['details'] ?? '';
          } else if (parcel?['description'] != null) {
            itemDetails = parcel!['description'].toString();
          }
          
          return (delivery['parcel_id']?.toString().toLowerCase().contains(query.toLowerCase()) ?? false) ||
                 (delivery['sender_phone']?.toString().contains(query) ?? false) ||
                 (delivery['receiver_phone']?.toString().contains(query) ?? false) ||
                 (itemName.toLowerCase().contains(query.toLowerCase())) ||
                 (itemDetails.toLowerCase().contains(query.toLowerCase()));
        }).toList();
      }
    });
  }

  void _showDeliveryDetails(Map<String, dynamic> delivery) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text('รายละเอียดการส่ง #${delivery['delivery_id']}'),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // แสดงรูปภาพที่ถ่ายตอนส่งเสร็จ
                if (delivery['delivery_image'] != null && delivery['delivery_image'].toString().isNotEmpty) ...[
                  Container(
                    padding: EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.green[50],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.green[200]!),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.photo_camera, size: 18, color: Colors.green),
                            SizedBox(width: 8),
                            Text(
                              'รูปภาพยืนยันการส่ง',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: Colors.green[700],
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: SizedBox(
                            width: 250,
                            height: 200,
                            child: Image.network(
                              delivery['delivery_image'].toString(),
                              fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return Container(
                                height: 200,
                                color: Colors.grey[300],
                                child: Center(
                                  child: Icon(Icons.broken_image, size: 48, color: Colors.grey),
                                ),
                              );
                            },
                            loadingBuilder: (context, child, loadingProgress) {
                              if (loadingProgress == null) return child;
                              return Container(
                                height: 200,
                                child: Center(
                                  child: CircularProgressIndicator(
                                    value: loadingProgress.expectedTotalBytes != null
                                        ? loadingProgress.cumulativeBytesLoaded /
                                            loadingProgress.expectedTotalBytes!
                                        : null,
                                  ),
                                ),
                              );
                            },
                          ),
                            ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 12),
                ],
                _buildDetailRow('รหัสพัสดุ', delivery['parcel_id']?.toString() ?? 'ไม่ระบุ', Icons.inventory),
                SizedBox(height: 8),
                
                // ข้อมูลสินค้าที่แยกแล้ว
                if (delivery['parcels'] != null) ...[
                  Builder(
                    builder: (context) {
                      final parcel = delivery['parcels'];
                      String itemName = parcel?['item_name']?.toString() ?? '';
                      String itemDetails = '';
                      
                      if (itemName.isEmpty && parcel?['description'] != null) {
                        final parsed = _parseItemInfoStatic(parcel!['description'].toString());
                        itemName = parsed['name'] ?? '';
                        itemDetails = parsed['details'] ?? '';
                      } else if (parcel?['description'] != null) {
                        itemDetails = parcel!['description'].toString();
                      }
                      
                      return Column(
                        children: [
                          if (itemName.isNotEmpty) ...[
                            _buildDetailRow('ชื่อสินค้า', itemName, Icons.shopping_bag),
                            SizedBox(height: 8),
                          ],
                          if (itemDetails.isNotEmpty) ...[
                            _buildDetailRow('รายละเอียดสินค้า', itemDetails, Icons.description),
                            SizedBox(height: 8),
                          ],
                        ],
                      );
                    },
                  ),
                ],
                
                _buildDetailRow('ผู้ส่ง', delivery['parcels']?['sender']?['username']?.toString() ?? 'ไม่ระบุ', Icons.person_outline),
                SizedBox(height: 8),
                _buildDetailRow('ผู้รับ', delivery['parcels']?['receiver']?['username']?.toString() ?? 'ไม่ระบุ', Icons.person),
                SizedBox(height: 8),
                _buildDetailRow('เบอร์ผู้ส่ง', delivery['parcels']?['sender']?['phone']?.toString() ?? 'ไม่ระบุ', Icons.phone),
                SizedBox(height: 8),
                _buildDetailRow('เบอร์ผู้รับ', delivery['parcels']?['receiver']?['phone']?.toString() ?? 'ไม่ระบุ', Icons.phone),
                SizedBox(height: 8),
                _buildDetailRow('วันที่ส่ง', _formatDateTimeForPopup(delivery['updated_at']), Icons.access_time),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('ปิด'),
            ),
          ],
        );
      },
    );
  }

  // แยกชื่อสินค้าและรายละเอียดจากข้อความที่มีรูปแบบ "ชื่อ - รายละเอียด"
  Map<String, String> _parseItemInfo(String? description) {
    if (description == null || description.isEmpty) {
      return {'name': '', 'details': ''};
    }
    
    // แยกด้วยเครื่องหมาย " - " (space-dash-space)
    if (description.contains(' - ')) {
      List<String> parts = description.split(' - ');
      return {
        'name': parts[0].trim(),
        'details': parts.length > 1 ? parts.sublist(1).join(' - ').trim() : '',
      };
    }
    
    // ถ้าไม่มีเครื่องหมาย " - " ให้ใช้ทั้งหมดเป็นชื่อสินค้า
    return {'name': description.trim(), 'details': ''};
  }

  // ฟังก์ชัน static สำหรับแยกข้อมูลสินค้า
  static Map<String, String> _parseItemInfoStatic(String? description) {
    if (description == null || description.isEmpty) {
      return {'name': '', 'details': ''};
    }
    
    // แยกด้วยเครื่องหมาย " - " (space-dash-space)
    if (description.contains(' - ')) {
      List<String> parts = description.split(' - ');
      return {
        'name': parts[0].trim(),
        'details': parts.length > 1 ? parts.sublist(1).join(' - ').trim() : '',
      };
    }
    
    // ถ้าไม่มีเครื่องหมาย " - " ให้ใช้ทั้งหมดเป็นชื่อสินค้า
    return {'name': description.trim(), 'details': ''};
  }

  String _formatDateTimeForPopup(String? dateTimeStr) {
    if (dateTimeStr == null) return 'ไม่ระบุ';
    try {
      final dateTime = DateTime.parse(dateTimeStr);
      final now = DateTime.now();
      final difference = now.difference(dateTime);
      
      if (difference.inDays > 0) {
        return '${difference.inDays} วันที่แล้ว';
      } else if (difference.inHours > 0) {
        return '${difference.inHours} ชั่วโมงที่แล้ว';
      } else if (difference.inMinutes > 0) {
        return '${difference.inMinutes} นาทีที่แล้ว';
      } else {
        return 'เมื่อสักครู่';
      }
    } catch (e) {
      return 'ไม่ระบุ';
    }
  }

  Widget _buildDetailRow(String label, String value, IconData icon) {
    return Container(
      padding: EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.green[50],
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(icon, size: 18, color: Colors.green),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: Colors.grey[700],
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 14,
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: Text(
          'ประวัติการส่ง',
          style: TextStyle(
            fontFamily: "Kanit",
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: Colors.green,
        elevation: 0,
        iconTheme: IconThemeData(color: Colors.white),
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () {
            // ใช้ pop เพื่อกลับไปหน้าก่อนหน้า
            Navigator.pop(context);
          },
        ),
      ),
      body: Column(
        children: [
          // Search bar
          Container(
            padding: EdgeInsets.all(16),
            color: Colors.white,
            child: TextField(
              controller: _searchController,
              onChanged: _filterHistory,
              decoration: InputDecoration(
                hintText: 'ค้นหาด้วยรหัสพัสดุ, ชื่อสินค้า หรือเบอร์โทร...',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey[300]!),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.green),
                ),
              ),
            ),
          ),
          
          // Content
          Expanded(
            child: _isLoading
                ? Center(child: CircularProgressIndicator())
                : _filteredHistory.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.history, size: 64, color: Colors.grey),
                            SizedBox(height: 16),
                            Text(
                              'ไม่มีประวัติการส่ง',
                              style: TextStyle(
                                fontSize: 18,
                                color: Colors.grey[600],
                                fontFamily: "Kanit",
                              ),
                            ),
                          ],
                        ),
                      )
                    : Column(
                        children: [
                          // Stats header
                          Container(
                            padding: EdgeInsets.all(16),
                            color: Colors.white,
                            child: Row(
                              children: [
                                Icon(Icons.check_circle, color: Colors.green),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'ส่งสำเร็จทั้งหมด ${_filteredHistory.length} รายการ',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.green[700],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          
                          // History list
                          Expanded(
                            child: ListView.builder(
                              padding: const EdgeInsets.all(16),
                              itemCount: _filteredHistory.length,
                              itemBuilder: (context, index) {
                                final delivery = _filteredHistory[index];
                                return RiderDeliveryHistoryItem(
                                  delivery: delivery,
                                  onTap: () => _showDeliveryDetails(delivery),
                                );
                              },
                            ),
                          ),
                        ],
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
              color: Colors.grey,
              onTap: () {
                // ใช้ pop เพื่อกลับไปหน้าก่อนหน้า
                Navigator.pop(context);
              },
            ),
            BottomNavItem(
              icon: Icons.history,
              label: 'ประวัติ',
              color: Colors.green,
              onTap: null, // Current page
            ),
            BottomNavItem(
              icon: Icons.person,
              label: 'โปรไฟล์',
              color: Colors.grey,
              onTap: () {
                Navigator.pushReplacementNamed(context, '/rider-profile');
              },
            ),
          ],
        ),
      ),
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
          SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(color: color, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

// Rider delivery history item widget
class RiderDeliveryHistoryItem extends StatelessWidget {
  final Map<String, dynamic> delivery;
  final VoidCallback onTap;

  const RiderDeliveryHistoryItem({
    Key? key,
    required this.delivery,
    required this.onTap,
  }) : super(key: key);

  // แยกชื่อสินค้าและรายละเอียดจากข้อความที่มีรูปแบบ "ชื่อ - รายละเอียด"
  Map<String, String> _parseItemInfo(String? description) {
    if (description == null || description.isEmpty) {
      return {'name': '', 'details': ''};
    }
    
    // แยกด้วยเครื่องหมาย " - " (space-dash-space)
    if (description.contains(' - ')) {
      List<String> parts = description.split(' - ');
      return {
        'name': parts[0].trim(),
        'details': parts.length > 1 ? parts.sublist(1).join(' - ').trim() : '',
      };
    }
    
    // ถ้าไม่มีเครื่องหมาย " - " ให้ใช้ทั้งหมดเป็นชื่อสินค้า
    return {'name': description.trim(), 'details': ''};
  }

  @override
  Widget build(BuildContext context) {
    final parcel = delivery['parcels'];
    
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 4)],
          border: Border(
            left: BorderSide(
              color: Colors.green,
              width: 4,
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header with parcel info and status
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'พัสดุ #${delivery['parcel_id']}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: Colors.black87,
                        ),
                      ),
                      SizedBox(height: 4),
                      // แยกข้อมูลสินค้าจาก description
                      Builder(
                        builder: (context) {
                          // ลองใช้ item_name ก่อน ถ้าไม่มีให้แยกจาก description
                          String itemName = parcel?['item_name']?.toString() ?? '';
                          String itemDetails = '';
                          
                          if (itemName.isEmpty && parcel?['description'] != null) {
                            final parsed = _parseItemInfo(parcel!['description'].toString());
                            itemName = parsed['name'] ?? '';
                            itemDetails = parsed['details'] ?? '';
                          } else if (parcel?['description'] != null) {
                            itemDetails = parcel!['description'].toString();
                          }
                          
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // แสดงชื่อสินค้า
                              if (itemName.isNotEmpty)
                                Container(
                                  margin: EdgeInsets.only(top: 4),
                                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.blue[50],
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: Colors.blue[200]!),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.inventory_2, size: 14, color: Colors.blue[700]),
                                      SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          'ชื่อสินค้า: $itemName',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.blue[700],
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              // แสดงรายละเอียดสินค้า
                              if (itemDetails.isNotEmpty)
                                Container(
                                  margin: EdgeInsets.only(top: 4),
                                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.orange[50],
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: Colors.orange[200]!),
                                  ),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Icon(Icons.description, size: 14, color: Colors.orange[700]),
                                      SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          'รายละเอียด: $itemDetails',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.orange[700],
                                          ),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              // ถ้าไม่มีข้อมูลเลย
                              if (itemName.isEmpty && itemDetails.isEmpty)
                                Container(
                                  margin: EdgeInsets.only(top: 4),
                                  child: Text(
                                    'ไม่มีข้อมูลสินค้า',
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: Colors.grey[500],
                                      fontStyle: FontStyle.italic,
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.green.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.check_circle, size: 14, color: Colors.green),
                      SizedBox(width: 4),
                      Text(
                        'ส่งสำเร็จ',
                        style: TextStyle(
                          color: Colors.green,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            
            // Sender and Receiver info
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.blue[50],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.blue[200]!),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.person_outline, size: 16, color: Colors.blue),
                            SizedBox(width: 4),
                            Text(
                              'ผู้ส่ง',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.blue[700],
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 4),
                        Text(
                          parcel?['sender']?['username']?.toString() ?? 'ไม่ระบุชื่อ',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                        ),
                        Text(
                          parcel?['sender']?['phone']?.toString() ?? 'ไม่ระบุเบอร์',
                          style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Container(
                    padding: EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.green[50],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.green[200]!),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.person, size: 16, color: Colors.green),
                            SizedBox(width: 4),
                            Text(
                              'ผู้รับ',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.green[700],
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 4),
                        Text(
                          parcel?['receiver']?['username']?.toString() ?? 'ไม่ระบุชื่อ',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                        ),
                        Text(
                          parcel?['receiver']?['phone']?.toString() ?? 'ไม่ระบุเบอร์',
                          style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            
            // Delivery info
            Row(
              children: [
                Icon(Icons.access_time, size: 16, color: Colors.grey[600]),
                SizedBox(width: 4),
                Text(
                  'ส่งเสร็จเมื่อ: ${_formatDateTime(delivery['updated_at'])}',
                  style: TextStyle(color: Colors.grey[600], fontSize: 12),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatDateTime(String? dateTimeStr) {
    if (dateTimeStr == null) return 'ไม่ระบุ';
    try {
      final dateTime = DateTime.parse(dateTimeStr);
      final now = DateTime.now();
      final difference = now.difference(dateTime);
      
      if (difference.inDays > 0) {
        return '${difference.inDays} วันที่แล้ว';
      } else if (difference.inHours > 0) {
        return '${difference.inHours} ชั่วโมงที่แล้ว';
      } else if (difference.inMinutes > 0) {
        return '${difference.inMinutes} นาทีที่แล้ว';
      } else {
        return 'เมื่อสักครู่';
      }
    } catch (e) {
      return 'ไม่ระบุ';
    }
  }
}