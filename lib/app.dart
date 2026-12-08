import 'package:flutter/material.dart';
import 'auth_wrapper.dart';
import 'notification_service.dart';

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Firebase Backend Training',
      navigatorKey: navigatorKey,
      home: const AuthWrapper(),
    );
  }
}
