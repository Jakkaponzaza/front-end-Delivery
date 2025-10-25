import 'package:flutter/material.dart';
import '../models/delivery.dart';
import '../widgets/rider_tracking_screen.dart';

class RiderTrackingOptionsScreen extends StatelessWidget {
  final List<Delivery> deliveries;
  final String title;

  const RiderTrackingOptionsScreen({
    Key? key,
    required this.deliveries,
    required this.title,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // กรองพัสดุที่มีไรเดอร์ (ตรวจสอบให้แน่ใจว่าไม่ใช่ null หรือ empty)
    final deliveriesWithRiders = deliveries.where((d) => 
      d.riderId != null && 
      d.riderId!.isNotEmpty && 
      d.riderId != 'null' &&
      d.riderId != 'ยังไม่มีไรเดอร์'
    ).toList();
    
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header info
              Container(
                padding: EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.blue[50],
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.blue[200]!),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, color: Colors.blue),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'เลือกรูปแบบการติดตามไรเดอร์',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: Colors.blue[800],
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'พบไรเดอร์ที่กำลังทำงาน ${deliveriesWithRiders.length} คน',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.blue[600],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              
              SizedBox(height: 24),
              
              // แสดงข้อความเมื่อไม่มีไรเดอร์
              if (deliveriesWithRiders.isEmpty) ...[
                Container(
                  padding: EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.orange[50],
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.orange[200]!),
                  ),
                  child: Column(
                    children: [
                      Icon(Icons.info_outline, color: Colors.orange, size: 48),
                      SizedBox(height: 12),
                      Text(
                        'ยังไม่มีไรเดอร์รับงาน',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                          color: Colors.orange[800],
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'พัสดุของคุณยังรอไรเดอร์มารับงาน\nกรุณารอสักครู่',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.orange[600],
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                // Options
                if (deliveriesWithRiders.length > 1) ...[
                  // ปุ่มดูทั้งหมด (เฉพาะเมื่อมีมากกว่า 1 รายการ)
                  _buildTrackingOption(
                    context: context,
                    icon: Icons.map,
                    title: 'ติดตามไรเดอร์ทั้งหมด',
                    subtitle: 'ดูตำแหน่งไรเดอร์ทุกคนบนแผนที่เดียว',
                    color: Colors.blue,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => RiderTrackingScreen(
                            deliveries: deliveriesWithRiders,
                            title: 'ติดตามไรเดอร์ทั้งหมด (${deliveriesWithRiders.length} คน)',
                          ),
                        ),
                      );
                    },
                  ),
                  
                  SizedBox(height: 16),
                  
                  // Divider
                  Row(
                    children: [
                      Expanded(child: Divider()),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16),
                        child: Text(
                          'หรือเลือกติดตามรายบุคคล',
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 14,
                          ),
                        ),
                      ),
                      Expanded(child: Divider()),
                    ],
                  ),
                  
                  SizedBox(height: 16),
                ],
                
                // Individual tracking options
                Text(
                  deliveriesWithRiders.length > 1 ? 'ติดตามรายบุคคล' : 'ติดตามไรเดอร์',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey[800],
                  ),
                ),
                
                SizedBox(height: 12),
                
                Expanded(
                  child: ListView.builder(
                    itemCount: deliveriesWithRiders.length,
                    itemBuilder: (context, index) {
                      final delivery = deliveriesWithRiders[index];
                      return _buildDeliveryTrackingItem(
                        context: context,
                        delivery: delivery,
                        index: index,
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTrackingOption({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.3)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: Colors.grey[800],
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios, color: Colors.grey[400], size: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildDeliveryTrackingItem({
    required BuildContext context,
    required Delivery delivery,
    required int index,
  }) {
    final colors = [Colors.green, Colors.orange, Colors.purple, Colors.red, Colors.teal];
    final color = colors[index % colors.length];
    
    return Container(
      margin: EdgeInsets.only(bottom: 12),
      child: GestureDetector(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => RiderTrackingScreen(
                deliveries: [delivery],
                title: 'ติดตามไรเดอร์: ${delivery.riderId}',
              ),
            ),
          );
        },
        child: Container(
          padding: EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withOpacity(0.3)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 4,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              // Rider icon
              Container(
                padding: EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(Icons.delivery_dining, color: color, size: 20),
              ),
              
              SizedBox(width: 12),
              
              // Delivery info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'ไรเดอร์: ${delivery.riderId}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: Colors.grey[800],
                          ),
                        ),
                        SizedBox(width: 8),
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: color.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            delivery.getStatusDescription(),
                            style: TextStyle(
                              fontSize: 10,
                              color: color,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 4),
                    Text(
                      'สินค้า: ${delivery.itemName}',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey[600],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    SizedBox(height: 2),
                    Text(
                      'ผู้รับ: ${delivery.receiverPhoneNumber}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[500],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    SizedBox(height: 2),
                    Text(
                      'ปลายทาง: ${delivery.deliveryAddress.street}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[500],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              
              // Arrow
              Icon(Icons.arrow_forward_ios, color: Colors.grey[400], size: 16),
            ],
          ),
        ),
      ),
    );
  }
}