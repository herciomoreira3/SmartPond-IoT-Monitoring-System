// screens/splash_screen.dart
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart'; // TAMBAHAN untuk FCM permission
import 'package:flutter/material.dart';

import 'login_screen.dart';
import 'home_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  double _sliderPosition = 0.0;

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOutCubic),
    );

    _scaleAnimation = Tween<double>(begin: 0.92, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.elasticOut),
    );

    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.15), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _animationController,
            curve: Curves.easeOutCubic,
          ),
        );

    // Jalankan animasi
    _animationController.forward();

    // Request permission notifikasi setelah animasi selesai (UX lebih smooth)
    _animationController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _requestNotificationPermission();
      }
    });
  }

  // === REQUEST PERMISSION NOTIFIKASI FCM ===
  Future<void> _requestNotificationPermission() async {
    final messaging = FirebaseMessaging.instance;

    // Request permission (iOS & Android 13+)
    final settings = await messaging.requestPermission(
      alert: true,
      announcement: false,
      badge: true,
      carPlay: false,
      criticalAlert: false,
      provisional: false,
      sound: true,
    );

    if (settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional) {
      if (mounted) {
        debugPrint('Notifikasi diizinkan oleh user');
      }
    } else {
      if (mounted) {
        debugPrint('Notifikasi ditolak atau ditunda oleh user');
      }
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  void _onHorizontalDragUpdate(DragUpdateDetails details, double maxWidth) {
    setState(() {
      _sliderPosition += details.delta.dx / maxWidth;
      _sliderPosition = _sliderPosition.clamp(0.0, 1.0);
    });

    if (_sliderPosition >= 0.95) {
      _handleSlideComplete();
      setState(() => _sliderPosition = 0.0);
    }
  }

  void _onHorizontalDragEnd(DragEndDetails details) {
    if (_sliderPosition < 0.95) {
      setState(() => _sliderPosition = 0.0);
    }
  }

  void _handleSlideComplete() {
    final User? user = FirebaseAuth.instance.currentUser;

    if (user != null) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (context) => const HomeScreen()),
      );
    } else {
      _showLoginPopup();
    }
  }

  void _showLoginPopup() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(20),
          child: Container(
            height: MediaQuery.of(context).size.height * 0.85,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: const LoginScreen(),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final sliderWidth = size.width * 0.80;
    final knobSize = 70.0;
    const double logoHeight = 320.0;

    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          // Logo dengan animasi slide up + fade + scale
          Expanded(
            flex: 3,
            child: Center(
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: SlideTransition(
                  position: _slideAnimation,
                  child: ScaleTransition(
                    scale: _scaleAnimation,
                    child: Image.asset(
                      'assets/3.png',
                      height: logoHeight,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Slider premium
          Padding(
            padding: const EdgeInsets.only(bottom: 100.0),
            child: SizedBox(
              width: sliderWidth,
              height: 70,
              child: Stack(
                alignment: Alignment.centerLeft,
                children: [
                  // Track background
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.grey[200]!.withOpacity(0.9),
                          Colors.grey[300]!.withOpacity(0.9),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(35),
                      border: Border.all(color: Colors.white, width: 3),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.08),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                  ),

                  // Filled progress
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      width: sliderWidth * _sliderPosition,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xFF1976D2),
                            Color(0xFF42A5F5),
                            Color(0xFF90CAF9),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(35),
                      ),
                    ),
                  ),

                  // Shine soft
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(35),
                      child: Container(
                        width: sliderWidth * 0.5,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.white.withOpacity(0.35),
                              Colors.transparent,
                            ],
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Hint arrow
                  Align(
                    alignment: Alignment.centerRight,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 20),
                      child: Icon(
                        Icons.arrow_forward_ios_rounded,
                        color: Colors.grey[400],
                        size: 20,
                      ),
                    ),
                  ),

                  // Text
                  Center(
                    child: Text(
                      'slide to continue',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                        color: _sliderPosition > 0.3
                            ? Colors.white
                            : Colors.grey[700],
                      ),
                    ),
                  ),

                  // Knob
                  GestureDetector(
                    onHorizontalDragUpdate: (details) =>
                        _onHorizontalDragUpdate(
                          details,
                          sliderWidth - knobSize,
                        ),
                    onHorizontalDragEnd: _onHorizontalDragEnd,
                    child: Align(
                      alignment: Alignment(-1 + 2 * _sliderPosition, 0),
                      child: Container(
                        width: knobSize,
                        height: knobSize,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            colors: [Colors.white, Color(0xFFE3F2FD)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          border: Border.all(color: Colors.white, width: 5),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.2),
                              blurRadius: 15,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.arrow_forward_ios_rounded,
                          color: Color(0xFF1976D2),
                          size: 34,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
