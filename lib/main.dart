// main.dart

import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';

import 'screens/splash_screen.dart';
import 'firebase_options.dart';
import 'services/firebase_services.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (kDebugMode) {
    HttpOverrides.global = _MyHttpOverrides();
  }

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  await FirebaseServices.initializeAppData().catchError((e) {
    if (kDebugMode) print('Non-critical init error: $e');
  });

  // OneSignal Initialization
  OneSignal.initialize("266acdb1-612d-48e9-9198-4613908f16be");
  OneSignal.Notifications.requestPermission(true);

  // Debug: Monitor subscription changes
  OneSignal.User.pushSubscription.addObserver((state) {
    debugPrint('=== OneSignal Subscription Changed ===');
    debugPrint('Opted In: ${state.current?.optedIn}');
    debugPrint('Subscription ID: ${state.current?.id}');
    debugPrint('Token: ${state.current?.token}');
    debugPrint('External ID: ${OneSignal.User.getExternalId()}');
    debugPrint('=====================================');
  });

  // Debug: Monitor foreground notification (opsional)
  OneSignal.Notifications.addForegroundWillDisplayListener((event) {
    debugPrint('Foreground notification received: ${event.notification.body}');
    event.preventDefault();
    event.notification.display();
  });

  runApp(const MyApp());
}

class _MyHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return super.createHttpClient(context)
      ..badCertificateCallback = (cert, host, port) => true;
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SmarPond',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.blue,
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0077BE),
          brightness: Brightness.light,
        ),
      ),
      home: const SplashScreen(),
    );
  }
}
