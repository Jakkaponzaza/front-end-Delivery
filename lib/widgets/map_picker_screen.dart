import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import '../services/location_service.dart';
import '../services/map_service.dart';

class MapPickerScreen extends StatefulWidget {
  final LatLng? initialPosition;
  final String title;

  const MapPickerScreen({
    Key? key,
    this.initialPosition,
    this.title = 'เลือกตำแหน่ง',
  }) : super(key: key);

  @override
  State<MapPickerScreen> createState() => _MapPickerScreenState();
}

class _MapPickerScreenState extends State<MapPickerScreen> {
  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();
  
  LatLng? _selectedPosition; // เปลี่ยนเป็น nullable
  PlaceResult? _selectedPlace;
  List<PlaceResult> _searchResults = [];
  bool _isLoading = true; // เริ่มต้นเป็น true
  bool _isSearching = false;
  bool _mapReady = false; // เพิ่ม flag สำหรับตรวจสอบว่า map พร้อมแล้ว

  @override
  void initState() {
    super.initState();
    _initializePosition();
  }

  /// เริ่มต้นตำแหน่ง
  Future<void> _initializePosition() async {
    if (widget.initialPosition != null) {
      setState(() {
        _selectedPosition = widget.initialPosition!;
        _isLoading = false;
      });
      await _reverseGeocodeSelectedPosition();
    } else {
      // ดึงตำแหน่งปัจจุบันอัตโนมัติเมื่อเปิดแผนที่
      await _getCurrentLocation();
    }
  }

  /// ดึงตำแหน่งปัจจุบัน
  Future<void> _getCurrentLocation() async {
    if (!mounted) return;
    
    setState(() {
      _isLoading = true;
    });

    try {
      final position = await LocationService.instance.getCurrentPosition();
      
      if (position != null && mounted) {
        // ตรวจสอบว่าตำแหน่งอยู่ในประเทศไทยหรือไม่
        bool isInThailand = position.latitude >= 5.0 && 
                           position.latitude <= 21.0 && 
                           position.longitude >= 97.0 && 
                           position.longitude <= 106.0;
        
        // ถ้าไม่อยู่ในไทย (emulator) ใช้ตำแหน่งเริ่มต้นกรุงเทพฯ
        if (!isInThailand) {
          final defaultLatLng = LatLng(13.7563, 100.5018);
          
          if (mounted) {
            setState(() {
              _selectedPosition = defaultLatLng;
              _isLoading = false;
            });
            
            if (_mapReady) {
              _mapController.move(defaultLatLng, 16.0);
            }
            
            await _reverseGeocodeSelectedPosition();
          }
          return;
        }
        
        // ใช้ตำแหน่งจริง (เครื่องจริง)
        final latLng = LatLng(position.latitude, position.longitude);
        setState(() {
          _selectedPosition = latLng;
          _isLoading = false;
        });
        
        if (_mapReady) {
          _mapController.move(latLng, 16.0);
        }
        
        await _reverseGeocodeSelectedPosition();
      } else {
        // ถ้าดึงตำแหน่งไม่ได้ ใช้กรุงเทพฯ
        if (mounted) {
          setState(() {
            _isLoading = false;
            _selectedPosition ??= LatLng(13.7563, 100.5018);
          });
        }
      }
    } catch (e) {
      // ถ้าเกิดข้อผิดพลาด ใช้กรุงเทพฯ
      if (mounted) {
        setState(() {
          _isLoading = false;
          _selectedPosition ??= LatLng(13.7563, 100.5018);
        });
      }
    }
  }

  /// ค้นหาสถานที่
  Future<void> _searchPlaces(String query) async {
    if (query.trim().isEmpty) {
      setState(() {
        _searchResults = [];
        _isSearching = false;
      });
      return;
    }

    setState(() {
      _isSearching = true;
    });

    try {
      final results = await MapService.searchPlaces(query);
      setState(() {
        _searchResults = results;
      });
    } catch (e) {
      _showSnackBar('เกิดข้อผิดพลาดในการค้นหา: $e');
    } finally {
      setState(() {
        _isSearching = false;
      });
    }
  }

  /// แปลงพิกัดเป็นที่อยู่
  Future<void> _reverseGeocodeSelectedPosition() async {
    if (_selectedPosition == null) return;
    
    try {
      final place = await MapService.reverseGeocode(
        _selectedPosition!.latitude,
        _selectedPosition!.longitude,
      );
      setState(() {
        _selectedPlace = place;
      });
    } catch (e) {
      print('Error reverse geocoding: $e');
    }
  }

  /// เลือกสถานที่จากผลการค้นหา
  void _selectPlace(PlaceResult place) {
    setState(() {
      _selectedPosition = place.latLng;
      _selectedPlace = place;
      _searchResults = [];
      _searchController.clear();
    });
    _mapController.move(place.latLng, 16.0);
  }

  /// แสดง SnackBar
  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  /// ยืนยันการเลือกตำแหน่ง
  void _confirmSelection() {
    Navigator.of(context).pop({
      'position': _selectedPosition,
      'place': _selectedPlace,
      'address': _selectedPlace?.shortAddress ?? 'ตำแหน่งที่เลือก',
    });
  }

  @override
  Widget build(BuildContext context) {
    // ใช้ตำแหน่งเริ่มต้นถ้ายังไม่ได้ดึง GPS
    final displayPosition = _selectedPosition ?? LatLng(13.7563, 100.5018);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 1,
        actions: [
          TextButton(
            onPressed: _confirmSelection,
            child: Text(
              'ยืนยัน',
              style: TextStyle(
                color: Colors.green,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          // แผนที่
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: displayPosition,
              initialZoom: 16.0,
              onTap: (tapPosition, point) {
                setState(() {
                  _selectedPosition = point;
                });
                _reverseGeocodeSelectedPosition();
              },
              onMapReady: () {
                setState(() {
                  _mapReady = true;
                });
              },
            ),
            children: [
              // Tile Layer
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.delivery_app',
              ),
              // Marker Layer
              MarkerLayer(
                markers: [
                  Marker(
                    point: displayPosition,
                    width: 40,
                    height: 40,
                    child: Icon(
                      Icons.location_pin,
                      color: Colors.red,
                      size: 40,
                    ),
                  ),
                ],
              ),
            ],
          ),

          // Search Bar
          Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: Column(
              children: [
                // Search Input
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black26,
                        blurRadius: 4,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'ค้นหาสถานที่...',
                      prefixIcon: Icon(Icons.search),
                      suffixIcon: _isSearching
                          ? Padding(
                              padding: EdgeInsets.all(12),
                              child: SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                            )
                          : _searchController.text.isNotEmpty
                              ? IconButton(
                                  icon: Icon(Icons.clear),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() {
                                      _searchResults = [];
                                    });
                                  },
                                )
                              : null,
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                    ),
                    onChanged: _searchPlaces,
                  ),
                ),

                // Search Results
                if (_searchResults.isNotEmpty)
                  Container(
                    margin: EdgeInsets.only(top: 8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black26,
                          blurRadius: 4,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: _searchResults.length,
                      itemBuilder: (context, index) {
                        final place = _searchResults[index];
                        return ListTile(
                          leading: Icon(Icons.location_on, color: Colors.grey),
                          title: Text(
                            place.shortAddress,
                            style: TextStyle(fontSize: 14),
                          ),
                          subtitle: Text(
                            place.displayName,
                            style: TextStyle(fontSize: 12, color: Colors.grey),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onTap: () => _selectPlace(place),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),

          // Selected Address Info
          Positioned(
            bottom: 80,
            left: 16,
            right: 16,
            child: Container(
              padding: EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black26,
                    blurRadius: 4,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'ตำแหน่งที่เลือก',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    _selectedPlace?.shortAddress ?? 'กำลังโหลด...',
                    style: TextStyle(fontSize: 14),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'พิกัด: ${displayPosition.latitude.toStringAsFixed(6)}, ${displayPosition.longitude.toStringAsFixed(6)}',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Current Location Button
          Positioned(
            bottom: 16,
            right: 16,
            child: FloatingActionButton(
              onPressed: () async {
                // บังคับดึงตำแหน่งใหม่ทุกครั้งที่กด
                await _getCurrentLocation();
              },
              backgroundColor: Colors.green,
              heroTag: 'current_location_btn',
              child: Icon(Icons.my_location, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
}