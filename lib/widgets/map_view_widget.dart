import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'dart:math' as math;
import '../services/map_service.dart';

class MapViewWidget extends StatefulWidget {
  final LatLng? pickupLocation;
  final LatLng? deliveryLocation;
  final LatLng? riderLocation;
  final bool showRiderLocation;
  final String? pickupAddress;
  final String? deliveryAddress;
  final bool showRoute;
  final double height;

  const MapViewWidget({
    Key? key,
    this.pickupLocation,
    this.deliveryLocation,
    this.riderLocation,
    this.pickupAddress,
    this.deliveryAddress,
    this.showRoute = true,
    this.showRiderLocation = false,
    this.height = 200,
  }) : super(key: key);

  @override
  State<MapViewWidget> createState() => _MapViewWidgetState();
}

class _MapViewWidgetState extends State<MapViewWidget> {
  final MapController _mapController = MapController();
  RouteResult? _route;
  bool _isLoadingRoute = false;

  @override
  void initState() {
    super.initState();
    _loadRoute();
  }

  @override
  void didUpdateWidget(MapViewWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pickupLocation != widget.pickupLocation ||
        oldWidget.deliveryLocation != widget.deliveryLocation) {
      _loadRoute();
    }
  }

  /// โหลดเส้นทาง
  Future<void> _loadRoute() async {
    if (!widget.showRoute ||
        widget.pickupLocation == null ||
        widget.deliveryLocation == null) {
      return;
    }

    setState(() {
      _isLoadingRoute = true;
    });

    try {
      final route = await MapService.getRoute(
        widget.pickupLocation!,
        widget.deliveryLocation!,
      );
      setState(() {
        _route = route;
      });
    } catch (e) {
      print('Error loading route: $e');
    } finally {
      setState(() {
        _isLoadingRoute = false;
      });
    }
  }

  /// คำนวณขอบเขตแผนที่ที่เหมาะสม
  LatLngBounds? _calculateBounds() {
    final points = <LatLng>[];
    
    // ตรวจสอบว่าพิกัดไม่เป็น null, NaN หรือ Infinity
    if (widget.pickupLocation != null && 
        _isValidLatLng(widget.pickupLocation!)) {
      points.add(widget.pickupLocation!);
    }
    if (widget.deliveryLocation != null && 
        _isValidLatLng(widget.deliveryLocation!)) {
      points.add(widget.deliveryLocation!);
    }
    if (widget.riderLocation != null && 
        _isValidLatLng(widget.riderLocation!)) {
      points.add(widget.riderLocation!);
    }

    if (points.isEmpty || points.length < 2) return null;

    double minLat = points.first.latitude;
    double maxLat = points.first.latitude;
    double minLng = points.first.longitude;
    double maxLng = points.first.longitude;

    for (final point in points) {
      minLat = math.min(minLat, point.latitude);
      maxLat = math.max(maxLat, point.latitude);
      minLng = math.min(minLng, point.longitude);
      maxLng = math.max(maxLng, point.longitude);
    }
    
    // ตรวจสอบว่า bounds ถูกต้อง
    if (minLat.isNaN || minLat.isInfinite || maxLat.isNaN || maxLat.isInfinite ||
        minLng.isNaN || minLng.isInfinite || maxLng.isNaN || maxLng.isInfinite) {
      return null;
    }

    return LatLngBounds(
      LatLng(minLat, minLng),
      LatLng(maxLat, maxLng),
    );
  }

  /// ตรวจสอบว่าพิกัดถูกต้อง
  bool _isValidLatLng(LatLng latLng) {
    return !latLng.latitude.isNaN && 
           !latLng.latitude.isInfinite &&
           !latLng.longitude.isNaN && 
           !latLng.longitude.isInfinite &&
           latLng.latitude >= -90 && 
           latLng.latitude <= 90 &&
           latLng.longitude >= -180 && 
           latLng.longitude <= 180;
  }

  @override
  Widget build(BuildContext context) {
    final bounds = _calculateBounds();
    
    // หาจุดศูนย์กลางที่ถูกต้อง
    LatLng getValidCenter() {
      if (widget.pickupLocation != null && _isValidLatLng(widget.pickupLocation!)) {
        return widget.pickupLocation!;
      }
      if (widget.deliveryLocation != null && _isValidLatLng(widget.deliveryLocation!)) {
        return widget.deliveryLocation!;
      }
      if (widget.riderLocation != null && _isValidLatLng(widget.riderLocation!)) {
        return widget.riderLocation!;
      }
      // Default: กรุงเทพ
      return LatLng(13.7563, 100.5018);
    }
    
    final center = getValidCenter();
    final zoom = bounds != null ? 12.0 : 15.0;
    
    // ตรวจสอบว่า zoom ถูกต้อง
    final validZoom = (zoom.isNaN || zoom.isInfinite) ? 15.0 : zoom;
    
    return Container(
      height: widget.height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey[300]!),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Stack(
          children: [
            FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: center,
                initialZoom: validZoom,
                minZoom: 5.0,
                maxZoom: 18.0,
                onMapReady: () {
                  if (bounds != null) {
                    try {
                      _mapController.fitCamera(
                        CameraFit.bounds(
                          bounds: bounds,
                          padding: EdgeInsets.all(20),
                        ),
                      );
                    } catch (e) {
                      // ถ้า fitCamera ล้มเหลว ไม่ต้องทำอะไร
                    }
                  }
                },
              ),
              children: [
                // Tile Layer
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.delivery_app',
                ),

                // Route Layer
                if (_route != null && _route!.coordinates.isNotEmpty)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: _route!.coordinates,
                        strokeWidth: 4.0,
                        color: Colors.blue,
                      ),
                    ],
                  ),

                // Marker Layer
                MarkerLayer(
                  markers: [
                    // Pickup Marker
                    if (widget.pickupLocation != null)
                      Marker(
                        point: widget.pickupLocation!,
                        width: 40,
                        height: 40,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.green,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: Icon(
                            Icons.home,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),

                    // Delivery Marker
                    if (widget.deliveryLocation != null)
                      Marker(
                        point: widget.deliveryLocation!,
                        width: 40,
                        height: 40,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.red,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: Icon(
                            Icons.location_on,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),

                    // Rider Marker
                    if (widget.riderLocation != null && widget.showRiderLocation)
                      Marker(
                        point: widget.riderLocation!,
                        width: 40,
                        height: 40,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.blue,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black26,
                                blurRadius: 4,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Icon(
                            Icons.delivery_dining,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),

            // Loading Overlay
            if (_isLoadingRoute)
              Container(
                color: Colors.black26,
                child: Center(
                  child: CircularProgressIndicator(),
                ),
              ),

            // Route Info
            if (_route != null)
              Positioned(
                top: 8,
                left: 8,
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(4),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black26,
                        blurRadius: 2,
                        offset: Offset(0, 1),
                      ),
                    ],
                  ),
                  child: Text(
                    '${_route!.formattedDistance} • ${_route!.formattedDuration}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

