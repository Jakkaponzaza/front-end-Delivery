import 'dart:async';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:delivery_app/services/auth_service.dart';
import 'package:delivery_app/services/delivery_service.dart';

import 'package:delivery_app/models/delivery.dart';
import 'package:delivery_app/models/address.dart';
import 'package:delivery_app/widgets/login_screen.dart';
import 'package:delivery_app/widgets/create_delivery_screen.dart';
import 'package:delivery_app/widgets/user_profile_screen.dart';
import 'package:delivery_app/widgets/map_view_widget.dart';
import 'package:delivery_app/widgets/rider_tracking_screen.dart';
import 'package:delivery_app/widgets/rider_tracking_options_screen.dart';
import 'package:delivery_app/widgets/user_tracking_screen.dart';

class UserHomeScreen extends StatefulWidget {
  final AuthService authService;

  const UserHomeScreen({Key? key, required this.authService}) : super(key: key);

  @override
  _UserHomeScreenState createState() => _UserHomeScreenState();
}

class _UserHomeScreenState extends State<UserHomeScreen> {
  late DeliveryService _deliveryService;
  List<Delivery> _deliveries = [];
  bool _isLoading = true;
  bool _isCreatingDelivery = false;
  bool _isRefreshing = false;
  Timer? _refreshTimer; // เก็บ Timer reference เพื่อ dispose

  @override
  void initState() {
    super.initState();
    _deliveryService = DeliveryService();
    _loadDeliveries();
    
    // ยกเลิก Timer เก่าก่อน (ถ้ามี)
    _refreshTimer?.cancel();
    
    // สร้าง Timer ใหม่
    _refreshTimer = Timer.periodic(Duration(seconds: 10), (timer) {
      if (mounted) {
        _loadDeliveries(showLoading: false);
      } else {
        timer.cancel();
      }
    });
  }

  Future<void> _loadDeliveries({bool showLoading = true}) async {
    if (!mounted) return;
    
    if (showLoading && _deliveries.isEmpty) {
      setState(() {
        _isLoading = true;
      });
    }

    try {
      if (widget.authService.currentUser != null) {
        final deliveries = await _deliveryService.getDeliveriesForUser(
          widget.authService.currentUser!['user_id'].toString(),
        );
        
        if (mounted) {
          setState(() {
            _deliveries = deliveries;
            if (showLoading) _isLoading = false;
          });
        }
      }
    } catch (e) {
      if (mounted && showLoading) {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('ไม่สามารถโหลดรายการจัดส่ง: $e')),
        );
      }
    }
  }

  void _logout() {
    widget.authService.logout();
    Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    return HomePage(
      onLogout: _logout,
      onCreateDelivery: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => CreateDeliveryScreen(
              authService: widget.authService,
              deliveryService: _deliveryService,
            ),
          ),
        ).then((value) async {
          if (value == true) {
            await Future.delayed(Duration(milliseconds: 500));
            _loadDeliveries();
          }
        });
      },
      deliveries: _deliveries,
      isLoading: _isLoading,
      authService: widget.authService,
      onNavigateToHistory: () {
        // ใช้ push แทน pushReplacement เพื่อให้ pop กลับได้
        Navigator.pushNamed(context, '/user-history');
      },
      onNavigateToProfile: () {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => const UserProfileScreen(),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _refreshTimer?.cancel(); // ยกเลิก Timer ก่อน dispose
    _deliveryService.dispose();
    super.dispose();
  }
}

class HomePage extends StatelessWidget {
  final VoidCallback onLogout;
  final VoidCallback onCreateDelivery;
  final List<Delivery> deliveries;
  final bool isLoading;
  final VoidCallback onNavigateToHistory;
  final VoidCallback onNavigateToProfile;
  final AuthService authService;

  const HomePage({
    required this.onLogout,
    required this.onCreateDelivery,
    required this.deliveries,
    required this.isLoading,
    required this.onNavigateToHistory,
    required this.onNavigateToProfile,
    required this.authService,
  });

  @override
  Widget build(BuildContext context) {
    final outgoingDeliveries = deliveries.where((d) => 
      d.senderId == authService.currentUser?['username'] &&
      (d.status == DeliveryStatus.waitingForRider || 
       d.status == DeliveryStatus.riderAccepted || 
       d.status == DeliveryStatus.riderPickedUp)
    ).toList();
    
    final incomingDeliveries = deliveries.where((d) => 
      (d.receiverPhoneNumber == authService.currentUser?['phone'] ||
       d.receiverPhoneNumber == authService.currentUser?['username']) &&
      d.senderId != authService.currentUser?['username'] &&
      (d.status == DeliveryStatus.waitingForRider || 
       d.status == DeliveryStatus.riderAccepted || 
       d.status == DeliveryStatus.riderPickedUp)
    ).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFE5E7EB),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              color: Colors.white,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const Center(
                    child: Text(
                      'รายการของฉัน',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    child: GestureDetector(
                      onTap: onLogout,
                      child: const Text(
                        'ออกจากระบบ',
                        style: TextStyle(color: Colors.red, fontSize: 14),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ElevatedButton.icon(
                            onPressed: onCreateDelivery,
                            icon: const Icon(Icons.add, size: 24),
                            label: const Text(
                              'สร้างรายการส่งของ',
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.blue,
                              minimumSize: const Size(double.infinity, 60),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                          
                          Text(
                            'พัสดุที่กำลังส่ง (${outgoingDeliveries.length})',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 8),
                          
                          if (outgoingDeliveries.isEmpty)
                            const Center(
                              child: Padding(
                                padding: EdgeInsets.all(16.0),
                                child: Text(
                                  'ไม่มีพัสดุที่กำลังส่ง',
                                  style: TextStyle(color: Colors.grey),
                                ),
                              ),
                            )
                          else ...[
                            ...outgoingDeliveries.map((delivery) => SimpleDeliveryCard(
                              delivery: delivery,
                              isOutgoing: true,
                            )).toList(),
                            
                            // ปุ่มดูไรเดอร์ทั้งหมด (แสดงเมื่อมีพัสดุที่กำลังส่ง)
                            const SizedBox(height: 12),
                            Container(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => RiderTrackingOptionsScreen(
                                        deliveries: outgoingDeliveries,
                                        title: 'ติดตามไรเดอร์ (ผู้ส่ง)',
                                      ),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.map, color: Colors.white),
                                label: const Text(
                                  'ดูตำแหน่งไรเดอร์ทั้งหมดบนแผนที่',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.blue,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                            ),
                          ],
                          
                          const SizedBox(height: 24),
                          const Divider(),
                          const SizedBox(height: 8),
                          
                          Text(
                            'พัสดุที่กำลังมาถึง (${incomingDeliveries.length})',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 8),
                          
                          if (incomingDeliveries.isEmpty)
                            const Center(
                              child: Padding(
                                padding: EdgeInsets.all(16.0),
                                child: Text(
                                  'ไม่มีพัสดุที่กำลังมาถึง',
                                  style: TextStyle(color: Colors.grey),
                                ),
                              ),
                            )
                          else ...[
                            ...incomingDeliveries.map((delivery) => SimpleDeliveryCard(
                              delivery: delivery,
                              isOutgoing: false,
                            )).toList(),
                            
                            // ปุ่มดูไรเดอร์ที่กำลังมาส่ง (แสดงเมื่อมีพัสดุที่กำลังมาถึง)
                            const SizedBox(height: 12),
                            Container(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => RiderTrackingOptionsScreen(
                                        deliveries: incomingDeliveries,
                                        title: 'ติดตามไรเดอร์ (ผู้รับ)',
                                      ),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.map, color: Colors.white),
                                label: const Text(
                                  'ดูตำแหน่งไรเดอร์ที่กำลังมาส่ง',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.orange,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              color: Colors.white,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  BottomNavItem(
                    icon: Icons.home,
                    label: 'หน้าหลัก',
                    color: Colors.blue,
                    onTap: null,
                  ),
                  BottomNavItem(
                    icon: Icons.history,
                    label: 'ประวัติ',
                    color: Colors.grey,
                    onTap: onNavigateToHistory,
                  ),
                  BottomNavItem(
                    icon: Icons.person,
                    label: 'โปรไฟล์',
                    color: Colors.grey,
                    onTap: onNavigateToProfile,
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

class SimpleDeliveryCard extends StatelessWidget {
  final Delivery delivery;
  final bool isOutgoing;

  const SimpleDeliveryCard({
    Key? key,
    required this.delivery,
    required this.isOutgoing,
  }) : super(key: key);

  Color _getStatusColor(DeliveryStatus status) {
    switch (status) {
      case DeliveryStatus.waitingForRider:
        return Colors.orange;
      case DeliveryStatus.riderAccepted:
        return Colors.blue;
      case DeliveryStatus.riderPickedUp:
        return Colors.purple;
      case DeliveryStatus.delivered:
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final statusColor = _getStatusColor(delivery.status);
    final hasRider = delivery.riderId != null && 
                    delivery.riderId!.isNotEmpty && 
                    delivery.riderId != 'null';
    
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 4)],
        border: Border(
          left: BorderSide(
            color: isOutgoing ? Colors.blue : Colors.orange, 
            width: 4
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  delivery.itemName,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  delivery.getStatusDescription(),
                  style: TextStyle(
                    color: statusColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          
          Text(
            'รายละเอียด: ${delivery.itemDescription}',
            style: const TextStyle(color: Colors.grey, fontSize: 14),
          ),
          const SizedBox(height: 8),
          
          Row(
            children: [
              Icon(Icons.person, size: 16, color: Colors.grey),
              const SizedBox(width: 4),
              Text(
                isOutgoing 
                  ? 'ผู้รับ: ${delivery.receiverPhoneNumber}'
                  : 'จาก: ${delivery.senderId}',
                style: const TextStyle(color: Colors.grey, fontSize: 14),
              ),
            ],
          ),
          const SizedBox(height: 4),
          
          Row(
            children: [
              Icon(Icons.location_on, size: 16, color: Colors.grey),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  isOutgoing
                    ? 'ส่งไปที่: ${delivery.deliveryAddress.street}'
                    : 'ส่งมาที่: ${delivery.deliveryAddress.street}',
                  style: const TextStyle(color: Colors.grey, fontSize: 14),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          
          Row(
            children: [
              Icon(Icons.motorcycle, size: 16, color: Colors.grey),
              const SizedBox(width: 4),
              Text(
                hasRider 
                  ? 'ไรเดอร์: ${delivery.riderId}'
                  : 'ยังไม่มีไรเดอร์รับงาน',
                style: const TextStyle(color: Colors.grey, fontSize: 14),
              ),
            ],
          ),
          const SizedBox(height: 8),
          
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                if (hasRider) {
                  // Navigate to individual rider tracking
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => UserTrackingScreen(
                        parcelId: delivery.id,
                        riderId: delivery.riderId,
                      ),
                    ),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('ยังไม่มีไรเดอร์รับงาน - ไม่สามารถติดตามได้'),
                      backgroundColor: Colors.orange,
                    ),
                  );
                }
              },
              icon: Icon(hasRider ? Icons.location_searching : Icons.location_off, size: 16),
              label: Text(
                hasRider ? 'ติดตามไรเดอร์' : 'รอไรเดอร์รับงาน', 
                style: TextStyle(fontSize: 14)
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: hasRider 
                  ? (isOutgoing ? Colors.blue[50] : Colors.orange[50])
                  : Colors.grey[50],
                foregroundColor: hasRider 
                  ? (isOutgoing ? Colors.blue : Colors.orange)
                  : Colors.grey,
                elevation: 0,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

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