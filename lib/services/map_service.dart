import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

class MapService {
  static const String _heigitApiKey = 'eyJvcmciOiI1YjNjZTM1OTc4NTExMTAwMDFjZjYyNDgiLCJpZCI6ImY4Y2RmZTY3YWM4MDQ3YWY4MWFmZmIyNjllMzlmNzlmIiwiaCI6Im11cm11cjY0In0=';
  static const String _nominatimBaseUrl = 'https://api.openrouteservice.org/geocode';
  static const Duration _timeout = Duration(seconds: 10);

  /// ค้นหาตำแหน่งจากข้อความ (Geocoding)
  static Future<List<PlaceResult>> searchPlaces(String query) async {
    try {
      if (query.trim().isEmpty) return [];

      final response = await http.get(
        Uri.parse('$_nominatimBaseUrl/search').replace(queryParameters: {
          'api_key': _heigitApiKey,
          'text': query,
          'boundary.country': 'TH', // จำกัดเฉพาะประเทศไทย
          'size': '10',
          'lang': 'th',
        }),
        headers: {
          'User-Agent': 'DeliveryApp/1.0',
          'Accept': 'application/json',
        },
      ).timeout(_timeout);

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        final List<dynamic> features = data['features'] ?? [];
        return features.map((item) => PlaceResult.fromHeiGITJson(item)).toList();
      } else {
        throw Exception('Failed to search places: ${response.statusCode}');
      }
    } catch (e) {
      print('Error searching places: $e');
      return [];
    }
  }

  /// แปลงพิกัดเป็นที่อยู่ (Reverse Geocoding)
  static Future<PlaceResult?> reverseGeocode(double lat, double lon) async {
    try {
      final response = await http.get(
        Uri.parse('$_nominatimBaseUrl/reverse').replace(queryParameters: {
          'api_key': _heigitApiKey,
          'point.lat': lat.toString(),
          'point.lon': lon.toString(),
          'lang': 'th',
          'size': '1',
        }),
        headers: {
          'User-Agent': 'DeliveryApp/1.0',
          'Accept': 'application/json',
        },
      ).timeout(_timeout);

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        final List<dynamic> features = data['features'] ?? [];
        if (features.isNotEmpty) {
          return PlaceResult.fromHeiGITJson(features[0]);
        }
        return null;
      } else {
        throw Exception('Failed to reverse geocode: ${response.statusCode}');
      }
    } catch (e) {
      print('Error reverse geocoding: $e');
      return null;
    }
  }

  /// ดึงเส้นทางระหว่างสองจุด (ใช้ HeiGIT OpenRouteService)
  static Future<RouteResult?> getRoute(LatLng start, LatLng end) async {
    try {
      final response = await http.post(
        Uri.parse('https://api.openrouteservice.org/v2/directions/driving-car'),
        headers: {
          'User-Agent': 'DeliveryApp/1.0',
          'Accept': 'application/json',
          'Content-Type': 'application/json',
          'Authorization': _heigitApiKey,
        },
        body: jsonEncode({
          'coordinates': [
            [start.longitude, start.latitude],
            [end.longitude, end.latitude],
          ],
          'format': 'geojson',
          'instructions': true,
        }),
      ).timeout(_timeout);

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        final List<dynamic> features = data['features'] ?? [];
        if (features.isNotEmpty) {
          return RouteResult.fromHeiGITJson(features[0]);
        }
      }
      return null;
    } catch (e) {
      print('Error getting route: $e');
      return null;
    }
  }
}

/// คลาสสำหรับเก็บข้อมูลสถานที่
class PlaceResult {
  final String placeId;
  final String displayName;
  final double latitude;
  final double longitude;
  final Map<String, dynamic> address;

  PlaceResult({
    required this.placeId,
    required this.displayName,
    required this.latitude,
    required this.longitude,
    required this.address,
  });

  factory PlaceResult.fromJson(Map<String, dynamic> json) {
    return PlaceResult(
      placeId: json['place_id']?.toString() ?? '',
      displayName: json['display_name'] ?? '',
      latitude: double.tryParse(json['lat']?.toString() ?? '0') ?? 0.0,
      longitude: double.tryParse(json['lon']?.toString() ?? '0') ?? 0.0,
      address: json['address'] ?? {},
    );
  }

  /// สำหรับ HeiGIT OpenRouteService API
  factory PlaceResult.fromHeiGITJson(Map<String, dynamic> json) {
    final geometry = json['geometry'] ?? {};
    final coordinates = geometry['coordinates'] ?? [0, 0];
    final properties = json['properties'] ?? {};
    
    return PlaceResult(
      placeId: properties['id']?.toString() ?? '',
      displayName: properties['label'] ?? '',
      latitude: coordinates.length > 1 ? coordinates[1].toDouble() : 0.0,
      longitude: coordinates.length > 0 ? coordinates[0].toDouble() : 0.0,
      address: properties,
    );
  }

  LatLng get latLng => LatLng(latitude, longitude);

  /// สร้างที่อยู่แบบย่อจาก address components
  String get shortAddress {
    // สำหรับ HeiGIT API
    if (address['label'] != null) {
      return address['label'];
    }
    
    // สำหรับ Nominatim API (fallback)
    final components = <String>[];
    
    if (address['house_number'] != null) {
      components.add(address['house_number']);
    }
    if (address['road'] != null) {
      components.add(address['road']);
    }
    if (address['suburb'] != null) {
      components.add(address['suburb']);
    }
    if (address['city'] != null || address['town'] != null) {
      components.add(address['city'] ?? address['town']);
    }
    if (address['state'] != null) {
      components.add(address['state']);
    }

    return components.isNotEmpty ? components.join(', ') : displayName;
  }
}

/// คลาสสำหรับเก็บข้อมูลเส้นทาง
class RouteResult {
  final List<LatLng> coordinates;
  final double distance; // เมตร
  final double duration; // วินาที

  RouteResult({
    required this.coordinates,
    required this.distance,
    required this.duration,
  });

  factory RouteResult.fromJson(Map<String, dynamic> json) {
    final geometry = json['geometry'];
    final coordinates = <LatLng>[];

    if (geometry != null && geometry['coordinates'] != null) {
      for (final coord in geometry['coordinates']) {
        if (coord is List && coord.length >= 2) {
          coordinates.add(LatLng(coord[1].toDouble(), coord[0].toDouble()));
        }
      }
    }

    return RouteResult(
      coordinates: coordinates,
      distance: (json['distance'] ?? 0).toDouble(),
      duration: (json['duration'] ?? 0).toDouble(),
    );
  }

  /// สำหรับ HeiGIT OpenRouteService API
  factory RouteResult.fromHeiGITJson(Map<String, dynamic> json) {
    final geometry = json['geometry'];
    final properties = json['properties'] ?? {};
    final coordinates = <LatLng>[];

    if (geometry != null && geometry['coordinates'] != null) {
      for (final coord in geometry['coordinates']) {
        if (coord is List && coord.length >= 2) {
          coordinates.add(LatLng(coord[1].toDouble(), coord[0].toDouble()));
        }
      }
    }

    return RouteResult(
      coordinates: coordinates,
      distance: (properties['segments']?[0]?['distance'] ?? 0).toDouble(),
      duration: (properties['segments']?[0]?['duration'] ?? 0).toDouble(),
    );
  }

  /// แปลงระยะทางเป็นข้อความ
  String get formattedDistance {
    if (distance < 1000) {
      return '${distance.round()} ม.';
    } else {
      return '${(distance / 1000).toStringAsFixed(1)} กม.';
    }
  }

  /// แปลงเวลาเป็นข้อความ
  String get formattedDuration {
    final minutes = (duration / 60).round();
    if (minutes < 60) {
      return '$minutes นาที';
    } else {
      final hours = (minutes / 60).floor();
      final remainingMinutes = minutes % 60;
      return '$hours ชม. $remainingMinutes นาที';
    }
  }
}