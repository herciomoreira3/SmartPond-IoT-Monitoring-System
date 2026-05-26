// widgets/custom_bottom_nav_bar.dart

import 'dart:ui';

import 'package:flutter/material.dart';

class CustomBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<NavigationDestination> destinations; // TERIMA DARI LUAR (DINAMIS)

  const CustomBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.destinations, // WAJIB DIPASS DARI HomeScreen
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                const Color(0xFF1976D2).withOpacity(0.9),
                const Color(0xFF42A5F5).withOpacity(0.9),
                const Color(0xFF90CAF9).withOpacity(0.9),
              ],
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.3),
                blurRadius: 20,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: NavigationBarTheme(
            data: NavigationBarThemeData(
              labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>((
                states,
              ) {
                return const TextStyle(
                  fontSize: 0,
                ); // Hilangkan text label sepenuhnya
              }),
              iconTheme: WidgetStateProperty.resolveWith<IconThemeData>((
                states,
              ) {
                if (states.contains(WidgetState.selected)) {
                  return const IconThemeData(color: Colors.white, size: 28);
                }
                return const IconThemeData(color: Colors.white70, size: 26);
              }),
              indicatorColor: Colors.white.withOpacity(0.4),
              indicatorShape: const StadiumBorder(),
            ),
            child: NavigationBar(
              selectedIndex: currentIndex,
              onDestinationSelected: onTap,
              animationDuration: const Duration(milliseconds: 600),
              backgroundColor: Colors.transparent,
              elevation: 0,
              height: 70,
              labelBehavior: NavigationDestinationLabelBehavior
                  .alwaysHide, // Sisakan icon saja
              destinations: destinations, // GUNAKAN YANG DIPASS DARI HomeScreen
            ),
          ),
        ),
      ),
    );
  }
}
