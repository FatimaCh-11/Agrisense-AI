import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_theme.dart';

class LeafSightSplashScreen extends StatefulWidget {
  const LeafSightSplashScreen({super.key});

  @override
  State<LeafSightSplashScreen> createState() => _LeafSightSplashScreenState();
}

class _LeafSightSplashScreenState extends State<LeafSightSplashScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 1700), () {
      if (mounted) context.go('/welcome');
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned(
              top: -112,
              left: -108,
              child: _softCircle(220, const Color(0xFFE5EBDD)),
            ),
            Positioned(
              top: 112,
              right: -82,
              child: _softCircle(176, const Color(0xFFFFF0D9)),
            ),
            Positioned(
              top: 38,
              right: 42,
              child: _softCircle(12, const Color(0xFFE9B95E)),
            ),
            SafeArea(
              child: Center(
                child: Transform.translate(
                  offset: const Offset(0, -20),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 76,
                          height: 76,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(23),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x1F183129),
                                blurRadius: 18,
                                offset: Offset(0, 8),
                              ),
                            ],
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Image.asset(
                            'assets/branding/agrisense_brand.png',
                            fit: BoxFit.cover,
                            semanticLabel: 'LeafSight leaf and field logo',
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'LeafSight',
                          style: TextStyle(
                            fontFamily: 'serif',
                            fontSize: 27,
                            height: 1.1,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.ink,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'لیف سائٹ',
                          textDirection: TextDirection.rtl,
                          style: GoogleFonts.notoNastaliqUrdu(
                            fontSize: 15,
                            height: 1.55,
                            color: AppTheme.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'ہر پتے کو سمجھیں',
                          textDirection: TextDirection.rtl,
                          style: GoogleFonts.notoNastaliqUrdu(
                            fontSize: 12,
                            height: 1.55,
                            color: const Color(0xFF547063),
                          ),
                        ),
                        const SizedBox(height: 3),
                        const Text(
                          'Every leaf, understood.',
                          style: TextStyle(
                            fontSize: 10,
                            letterSpacing: .35,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF85602E),
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'AgriSense AI',
                          style: TextStyle(
                            fontSize: 9,
                            letterSpacing: .4,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFA96A2D),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );

  Widget _softCircle(double size, Color color) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );
}
