import 'package:flutter/material.dart';
import 'package:delivery_app/widgets/login_screen.dart';
import 'package:delivery_app/widgets/register_user_screen.dart';
import 'package:delivery_app/widgets/register_rider_screen.dart';
import 'package:delivery_app/widgets/user_home_screen.dart';
import 'package:delivery_app/widgets/rider_my_jobs_screen.dart';
import 'package:delivery_app/widgets/user_history_screen.dart';
import 'package:delivery_app/widgets/rider_history_screen.dart';
import 'package:delivery_app/widgets/user_profile_screen.dart';
import 'package:delivery_app/widgets/rider_profile_screen.dart';
import 'package:delivery_app/services/auth_service.dart';


void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'j3k Express',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        fontFamily: 'Kanit',
      ),
      initialRoute: '/login',
      routes: {
        '/login': (context) => const LoginPage(),
        '/register-user': (context) => UserRegisterScreen(),
        '/register-rider': (context) => RiderRegisterScreen(),
        '/user-home': (context) => UserHomeScreen(authService: AuthService()),
        '/rider-home': (context) => CurrentTaskPage(riderId: AuthService().currentRider?['rider_id']?.toString() ?? ''),
        '/user-history': (context) => const UserHistoryScreen(),

        '/user-profile': (context) => const UserProfileScreen(),
        '/rider-profile': (context) => const RiderProfileScreen(),
      },
    );
  }
}