import 'package:flutter/material.dart';
import 'package:delivery_app/services/auth_service.dart';
import 'package:delivery_app/services/delivery_service.dart';
import 'package:delivery_app/models/delivery.dart';
import 'package:delivery_app/widgets/user_profile_screen.dart';

class UserHistoryScreen extends StatefulWidget {
  const UserHistoryScreen();

  @override
  _UserHistoryScreenState createState() => _UserHistoryScreenState();
}

class _UserHistoryScreenState extends State<UserHistoryScreen> {
  late DeliveryService _deliveryService;
  late AuthService _authService;
  List<Delivery> _deliveryHistory = [];
  List<Delivery> _filteredHistory = [];
  bool _isLoading = true;
  bool _isRefreshing = false; // เพิ่ม loading state สำหรับ refresh
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _deliveryService = DeliveryService();
    _authService = AuthService();
    _loadDeliveryHistory();
  }

  Future<void> _loadDeliveryHistory() async {
    setState(() {
      _isLoading = true;
    });

    try {
      if (_authService.currentUser != null) {
        final deliveries = await _deliveryService.getDeliveriesForUser(
          _authService.currentUser!['user_id'].toString(), // ใช้ user_id
        );
        
        // กรองเฉพาะพัสดุที่ส่งแล้ว (ทั้งที่เป็นผู้ส่งและผู้รับ)
        final history = deliveries.where((d) => 
          d.status == DeliveryStatus.delivered
        ).toList();
        
        // เรียงตามวันที่ล่าสุด
        history.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        
        setState(() {
          _deliveryHistory = history;
          _filteredHistory = history;
          _isLoading = false;
        });
      }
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
        _filteredHistory = _deliveryHistory;
      } else {
        _filteredHistory = _deliveryHistory.where((delivery) {
          return delivery.itemName.toLowerCase().contains(query.toLowerCase()) ||
                 delivery.itemDescription.toLowerCase().contains(query.toLowerCase()) ||
                 delivery.receiverPhoneNumber.contains(query) ||
                 delivery.deliveryAddress.label.toLowerCase().contains(query.toLowerCase());
        }).toList();
      }
    });
  }

  void _showDeliveryDetails(Delivery delivery) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text('รายละเอียดพัสดุ'),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // แสดงรูปภาพที่ไรเดอร์ถ่ายตอนส่งเสร็จ
                if (delivery.deliveryImage != null && delivery.deliveryImage!.isNotEmpty) ...[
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
                              delivery.deliveryImage!,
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
                _buildDetailRow('ชื่อสินค้า:', delivery.itemName, Icons.inventory),
                SizedBox(height: 12),
                _buildDetailRow('รายละเอียดสินค้า:', delivery.itemDescription, Icons.description),
                SizedBox(height: 12),
                _buildDetailRow('ผู้ส่ง:', delivery.senderId ?? 'ไม่ระบุ', Icons.person),
                SizedBox(height: 12),
                _buildDetailRow('ที่อยู่รับสินค้า:', 
                  '${delivery.pickupAddress.label}: ${delivery.pickupAddress.street}', Icons.home),
                SizedBox(height: 12),
                _buildDetailRow('ที่อยู่ส่งสินค้า:', 
                  '${delivery.deliveryAddress.label}: ${delivery.deliveryAddress.street}', Icons.location_on),
                SizedBox(height: 12),
                _buildDetailRow('สถานะ:', delivery.getStatusDescription(), Icons.local_shipping),
                SizedBox(height: 12),
                _buildDetailRow('วันที่สร้างรายการ:', 
                  '${delivery.createdAt.day}/${delivery.createdAt.month}/${delivery.createdAt.year} ${delivery.createdAt.hour}:${delivery.createdAt.minute.toString().padLeft(2, '0')}', Icons.calendar_today),
                if (delivery.updatedAt != null) ...[
                  SizedBox(height: 12),
                  _buildDetailRow('วันที่ส่งสำเร็จ:', 
                    '${delivery.updatedAt!.day}/${delivery.updatedAt!.month}/${delivery.updatedAt!.year} ${delivery.updatedAt!.hour}:${delivery.updatedAt!.minute.toString().padLeft(2, '0')}', Icons.check_circle),
                ],
                if (delivery.riderId != null) ...[
                  SizedBox(height: 12),
                  _buildDetailRow('รหัสไรเดอร์:', delivery.riderId!, Icons.motorcycle),
                ],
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
              color: Colors.blue[50],
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(icon, size: 18, color: Colors.blue),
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
      backgroundColor: const Color(0xFFE5E7EB),
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(16),
              color: Colors.white,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const Center(
                    child: Text(
                      'ประวัติการส่งของ',
                      style:
                          TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    child: GestureDetector(
                      onTap: () {
                        // ใช้ pop เพื่อกลับไปหน้าก่อนหน้า
                        Navigator.pop(context);
                      },
                      child: const Icon(
                        Icons.arrow_back,
                        color: Colors.blue,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Search bar
            if (!_isLoading && _deliveryHistory.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                color: Colors.white,
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'ค้นหาประวัติ (ชื่อสินค้า, ผู้รับ, ที่อยู่)',
                    prefixIcon: Icon(Icons.search),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();
                              _filterHistory('');
                            },
                          )
                        : null,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    filled: true,
                    fillColor: Colors.grey[50],
                  ),
                  onChanged: _filterHistory,
                ),
              ),

            // Main content
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _deliveryHistory.isEmpty
                      ? const Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.history,
                                size: 64,
                                color: Colors.grey,
                              ),
                              SizedBox(height: 16),
                              Text(
                                'ยังไม่มีประวัติการส่งของ',
                                style: TextStyle(
                                  fontSize: 18,
                                  color: Colors.grey,
                                ),
                              ),
                              SizedBox(height: 8),
                              Text(
                                'ระบบจะแสดงประวัติการส่งของของคุณที่นี่',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey,
                                ),
                              ),
                            ],
                          ),
                        )
                      : _filteredHistory.isEmpty
                          ? const Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.search_off,
                                    size: 64,
                                    color: Colors.grey,
                                  ),
                                  SizedBox(height: 16),
                                  Text(
                                    'ไม่พบประวัติที่ค้นหา',
                                    style: TextStyle(
                                      fontSize: 18,
                                      color: Colors.grey,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : Column(
                              children: [
                                // Results count
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                  color: Colors.grey[100],
                                  child: Row(
                                    children: [
                                      Icon(Icons.history, size: 16, color: Colors.grey),
                                      SizedBox(width: 8),
                                      Text(
                                        'พบประวัติ ${_filteredHistory.length} รายการ',
                                        style: TextStyle(
                                          color: Colors.grey[700],
                                          fontSize: 14,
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
                                      return DeliveryHistoryItem(
                                        delivery: delivery,
                                        currentUsername: _authService.currentUser!['username'],
                                        onTap: () => _showDeliveryDetails(delivery),
                                      );
                                    },
                                  ),
                                ),
                              ],
                            ),
            ),

            // Bottom Navigation
            Container(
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
                      Navigator.pop(context);
                    },
                  ),
                  BottomNavItem(
                    icon: Icons.history,
                    label: 'ประวัติ',
                    color: Colors.blue,
                    onTap: null, // Current page
                  ),
                  BottomNavItem(
                    icon: Icons.person,
                    label: 'โปรไฟล์',
                    color: Colors.grey,
                    onTap: () {
                      // Get current user from AuthService and pass to profile screen
                      final authService = AuthService();
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const UserProfileScreen(),
                        ),
                      );
                    },
                  ),
                ],
              ),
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
    required this.icon,
    required this.label,
    required this.color,
    this.onTap,
  });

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

// Delivery history item widget
class DeliveryHistoryItem extends StatelessWidget {
  final Delivery delivery;
  final String currentUsername;
  final VoidCallback onTap;

  const DeliveryHistoryItem({
    required this.delivery,
    required this.currentUsername,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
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
            // แสดงประเภทรายการ (ส่ง/รับ)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: delivery.senderId == currentUsername 
                    ? Colors.blue.withOpacity(0.1) 
                    : Colors.orange.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: delivery.senderId == currentUsername 
                      ? Colors.blue.withOpacity(0.3) 
                      : Colors.orange.withOpacity(0.3),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    delivery.senderId == currentUsername 
                        ? Icons.send 
                        : Icons.inbox,
                    size: 14,
                    color: delivery.senderId == currentUsername 
                        ? Colors.blue 
                        : Colors.orange,
                  ),
                  SizedBox(width: 4),
                  Text(
                    delivery.senderId == currentUsername 
                        ? 'ประวัติการส่ง' 
                        : 'ประวัติการรับ',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: delivery.senderId == currentUsername 
                          ? Colors.blue 
                          : Colors.orange,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: 8),
            // Header with item name and status
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    delivery.itemName,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: Colors.black87,
                    ),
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
            
            // Item description
            Container(
              padding: EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'รายละเอียด: ${delivery.itemDescription}',
                style: const TextStyle(
                  color: Colors.black87, 
                  fontSize: 14,
                ),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(height: 10),
            
            // Sender info
            Row(
              children: [
                Container(
                  padding: EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.blue[50],
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Icon(Icons.person, size: 16, color: Colors.blue),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'ผู้ส่ง: ${delivery.senderId ?? 'ไม่ระบุ'}',
                    style: const TextStyle(color: Colors.black87, fontSize: 14),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            
            // Address info
            Row(
              children: [
                Container(
                  padding: EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.orange[50],
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Icon(Icons.location_on, size: 16, color: Colors.orange),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'ส่งไปที่: ${delivery.deliveryAddress.label} (${delivery.deliveryAddress.street})',
                    style: const TextStyle(color: Colors.black87, fontSize: 14),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 2,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            
            // Date info
            Row(
              children: [
                Container(
                  padding: EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.purple[50],
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Icon(Icons.calendar_today, size: 16, color: Colors.purple),
                ),
                const SizedBox(width: 8),
                Text(
                  'วันที่ส่ง: ${delivery.createdAt.day}/${delivery.createdAt.month}/${delivery.createdAt.year}',
                  style: const TextStyle(color: Colors.black87, fontSize: 14),
                ),
              ],
            ),
            
            // Delivery completion date if available
            if (delivery.updatedAt != null) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Container(
                    padding: EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.green[50],
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Icon(Icons.check_circle_outline, size: 16, color: Colors.green),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'ส่งสำเร็จเมื่อ: ${delivery.updatedAt!.day}/${delivery.updatedAt!.month}/${delivery.updatedAt!.year}',
                    style: const TextStyle(color: Colors.green, fontSize: 14, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}