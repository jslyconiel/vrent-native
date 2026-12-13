import 'core/updates/vrent_update_service.dart';

import 'package:material_ui/material_ui.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'firebase_options.dart';
import 'core/theme/app_theme.dart';
import 'features/intro/intro_screen.dart';
import 'features/auth/auth_gate.dart';
import 'core/config/firebase_environment.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  await FirebaseEnvironment.configure();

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
      home: const VrentUpdateGate(child: AppEntry()),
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
