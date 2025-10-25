import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

class LocationService {
  static LocationService? _instance;
  static LocationService get instance => _instance ??= LocationService._();
  LocationService._();

  /// ตรวจสอบและขอ permission สำหรับ location
  Future<bool> requestLocationPermission() async {
    try {
      // ตรวจสอบ permission status
      PermissionStatus permission = await Permission.location.status;
      
      if (permission.isDenied) {
        // ขอ permission
        permission = await Permission.location.request();
      }
      
      if (permission.isPermanentlyDenied) {
        // แนะนำให้ผู้ใช้ไปเปิด permission ใน settings
        await openAppSettings();
        return false;
      }
      
      return permission.isGranted;
    } catch (e) {
      print('Error requesting location permission: $e');
      return false;
    }
  }

  /// ตรวจสอบว่า location service เปิดอยู่หรือไม่
  Future<bool> isLocationServiceEnabled() async {
    try {
      return await Geolocator.isLocationServiceEnabled();
    } catch (e) {
      print('Error checking location service: $e');
      return false;
    }
  }

  /// ดึงตำแหน่งปัจจุบัน
  Future<Position?> getCurrentPosition() async {
    try {
      // ตรวจสอบ permission
      bool hasPermission = await requestLocationPermission();
      if (!hasPermission) {
        throw Exception('Location permission denied');
      }

      // ตรวจสอบ location service
      bool serviceEnabled = await isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw Exception('Location service is disabled');
      }

      // ดึงตำแหน่งปัจจุบัน (ใช้ความแม่นยำสูงสุด)
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.best,
        forceAndroidLocationManager: false,
        timeLimit: Duration(seconds: 15),
      );
      
      return position;
    } catch (e) {
      return null;
    }
  }

  /// คำนวณระยะทางระหว่างสองจุด (เป็นเมตร)
  double calculateDistance(
    double startLatitude,
    double startLongitude,
    double endLatitude,
    double endLongitude,
  ) {
    return Geolocator.distanceBetween(
      startLatitude,
      startLongitude,
      endLatitude,
      endLongitude,
    );
  }

  /// แปลงระยะทางเป็นข้อความที่อ่านง่าย
  String formatDistance(double distanceInMeters) {
    if (distanceInMeters < 1000) {
      return '${distanceInMeters.round()} ม.';
    } else {
      double km = distanceInMeters / 1000;
      return '${km.toStringAsFixed(1)} กม.';
    }
  }

  /// ติดตามตำแหน่งแบบ real-time
  Stream<Position> getPositionStream() {
    const LocationSettings locationSettings = LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 10, // อัปเดตเมื่อเคลื่อนที่ 10 เมตร
    );

    return Geolocator.getPositionStream(locationSettings: locationSettings);
  }
}