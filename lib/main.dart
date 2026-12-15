import 'core/updates/vrent_update_service.dart';

import 'package:material_ui/material_ui.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'firebase_options.dart';
import 'core/theme/app_theme.dart';
import 'features/intro/intro_screen.dart';
import 'features/auth/auth_gate.dart';
import 'core/config/firebase_environment.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  await FirebaseEnvironment.configure();

  // App Check is initialized inside FirebaseEnvironment.configure(),
  // but we ensure it's ready before running the app.
  // Failures are handled inside the initialization and will not crash startup.

  runApp(const VRentApp());
}

class VRentApp extends StatelessWidget {
  const VRentApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'VRent',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      builder: (context, child) {
        if (!kIsWeb || child == null) {
          return child ?? const SizedBox.shrink();
        }

        return LayoutBuilder(
          builder: (context, constraints) {
            final usePhoneFrame =
                constraints.maxWidth >= 700 && constraints.maxHeight >= 700;

            if (!usePhoneFrame) {
              return ColoredBox(color: AppColors.background, child: child);
            }

            final availableWidth = constraints.maxWidth - 32;
            final availableHeight = constraints.maxHeight - 32;

            final frameWidth = availableWidth < 470 ? availableWidth : 470.0;
            final frameHeight = availableHeight < 940 ? availableHeight : 940.0;

            return ColoredBox(
              color: const Color(0xFF061711),
              child: Center(
                child: Container(
                  width: frameWidth,
                  height: frameHeight,
                  constraints: const BoxConstraints(
                    maxWidth: 470,
                    maxHeight: 940,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(36),
                    border: Border.all(
                      color: AppColors.gold.withValues(alpha: 0.38),
                      width: 2,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x66000000),
                        blurRadius: 36,
                        spreadRadius: 2,
                        offset: Offset(0, 18),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      const _WebAndroidStatusBar(),
                      Expanded(child: ClipRect(child: child)),
                      const _WebAndroidNavigationBar(),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
      home: const VrentUpdateGate(child: AppEntry()),
    );
  }
}

class _WebAndroidStatusBar extends StatelessWidget {
  const _WebAndroidStatusBar();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      alignment: Alignment.center,
      color: AppColors.background,
      child: Row(
        children: [
          const Text(
            'VRent',
            style: TextStyle(
              color: AppColors.sage,
              fontSize: 9,
              fontWeight: FontWeight.w700,
            ),
          ),
          const Spacer(),
          const Icon(Icons.wifi_rounded, size: 11, color: AppColors.sage),
          const SizedBox(width: 5),
          const Icon(
            Icons.battery_full_rounded,
            size: 12,
            color: AppColors.sage,
          ),
        ],
      ),
    );
  }
}

class _WebAndroidNavigationBar extends StatelessWidget {
  const _WebAndroidNavigationBar();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 18,
      alignment: Alignment.center,
      color: AppColors.background,
      child: Container(
        width: 96,
        height: 4,
        decoration: BoxDecoration(
          color: AppColors.sage.withValues(alpha: 0.75),
          borderRadius: BorderRadius.circular(20),
        ),
      ),
    );
  }
}

class AppEntry extends StatefulWidget {
  const AppEntry({super.key});

  @override
  State<AppEntry> createState() => _AppEntryState();
}

class _AppEntryState extends State<AppEntry> {
  late bool _showIntro;

  @override
  void initState() {
    super.initState();

    _showIntro = FirebaseAuth.instance.currentUser == null;
  }

  @override
  Widget build(BuildContext context) {
    if (_showIntro) {
      return IntroScreen(
        onGetStarted: () {
          setState(() {
            _showIntro = false;
          });
        },
      );
    }

    return const AuthGate();
  }
}
