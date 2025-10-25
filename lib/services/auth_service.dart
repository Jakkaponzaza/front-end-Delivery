import 'package:delivery_app/services/api_service.dart';

class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  Map<String, dynamic>? _currentUser;
  Map<String, dynamic>? _currentRider;

  Map<String, dynamic>? get currentUser => _currentUser;
  Map<String, dynamic>? get currentRider => _currentRider;

  bool get isLoggedIn => _currentUser != null || _currentRider != null;
  bool get isUser => _currentUser != null;
  bool get isRider => _currentRider != null;

  Future<Map<String, dynamic>?> loginUser(String phone, String password) async {
    try {
      final result = await ApiService.loginUser(phone: phone, password: password);
      if (result != null && result['error'] != true) {
        _currentUser = result;
        _currentRider = null;
        return result;
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> loginRider(String phone, String password) async {
    try {
      final result = await ApiService.loginRider(phone: phone, password: password);
      if (result != null && result['error'] != true) {
        _currentRider = result;
        _currentUser = null;
        return result;
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> registerUser({
    required String username,
    required String phone,
    required String password,
    String? profileImage,
  }) async {
    try {
      final result = await ApiService.registerUser(
        username: username,
        phone: phone,
        password: password,
        profileImage: profileImage,
      );
      if (result != null && result['error'] != true) {
        _currentUser = result;
        return result;
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> registerRider({
    required String name,
    required String phone,
    required String password,
    String? profileImage,
    String? vehicleImage,
    String? licensePlate,
    String? location,
  }) async {
    try {
      final result = await ApiService.registerRider(
        name: name,
        phone: phone,
        password: password,
        profileImage: profileImage,
        vehicleImage: vehicleImage,
        licensePlate: licensePlate,
        location: location,
      );
      if (result != null && result['error'] != true) {
        _currentRider = result;
        return result;
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  void setCurrentUser(Map<String, dynamic> user) {
    _currentUser = user;
    _currentRider = null;
  }

  void setCurrentRider(Map<String, dynamic> rider) {
    _currentRider = rider;
    _currentUser = null;
  }

  void updateCurrentUser(Map<String, dynamic> user) {
    _currentUser = user;
  }

  void logout() {
    _currentUser = null;
    _currentRider = null;
  }
}