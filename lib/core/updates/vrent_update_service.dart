import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

class VrentUpdateService {
  static bool _checking = false;

  static Future<void> check(BuildContext context) async {
    if (kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android ||
        _checking) {
      return;
    }

    _checking = true;

    try {
      final package = await PackageInfo.fromPlatform();
      final installed = int.tryParse(package.buildNumber);

      if (installed == null) return;

      final snapshot = await FirebaseFirestore.instance
          .collection('app_config')
          .doc('android_release')
          .get(const GetOptions(source: Source.server));

      final data = snapshot.data();

      if (data == null || data['enabled'] != true) return;

      final latest = data['versionCode'];
      final minimum = data['minimumVersionCode'];
      final version = data['versionName'];
      final download = data['downloadUrl'];
      final notes = data['releaseNotes'];

      if (latest is! int ||
          minimum is! int ||
          minimum < 0 ||
          minimum > latest ||
          latest <= installed ||
          version is! String ||
          download is! String) {
        return;
      }

      final uri = Uri.tryParse(download);

      if (uri == null ||
          uri.scheme != 'https' ||
          uri.userInfo.isNotEmpty ||
          !uri.host.endsWith('.backblazeb2.com') ||
          !uri.path.toLowerCase().endsWith('.apk')) {
        return;
      }

      final required = installed < minimum;

      if (!context.mounted) return;

      await showDialog<void>(
        context: context,
        barrierDismissible: !required,
        builder: (dialogContext) => PopScope(
          canPop: !required,
          child: AlertDialog(
            backgroundColor: const Color(0xFF102E25),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
              side: const BorderSide(color: Color(0xFFC6A15B)),
            ),
            title: const Column(
              children: [
                Icon(
                  Icons.system_update_rounded,
                  color: Color(0xFFC6A15B),
                  size: 56,
                ),
                SizedBox(height: 18),
                Text(
                  'A better VRent awaits.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Color(0xFFE8D5AE)),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Version $version is available.',
                    style: const TextStyle(color: Color(0xFFF5F1E8)),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    notes is String
                        ? notes
                        : 'Performance and security improvements.',
                    style: const TextStyle(color: Color(0xFFA9BFB1)),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    required
                        ? 'This update is required.'
                        : 'Update whenever you are ready.',
                    style: const TextStyle(color: Color(0xFFC6A15B)),
                  ),
                ],
              ),
            ),
            actions: [
              if (!required)
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Later'),
                ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFC6A15B),
                  foregroundColor: const Color(0xFF081F19),
                ),
                onPressed: () async {
                  try {
                    final opened = await launchUrl(
                      uri,
                      mode: LaunchMode.externalApplication,
                    );

                    if (!opened) {
                      throw StateError('Download unavailable');
                    }

                    if (!required && dialogContext.mounted) {
                      Navigator.of(dialogContext).pop();
                    }
                  } catch (_) {
                    if (!dialogContext.mounted) return;

                    ScaffoldMessenger.maybeOf(dialogContext)?.showSnackBar(
                      const SnackBar(
                        content: Text('Unable to open update download.'),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.download_rounded),
                label: const Text('Update now'),
              ),
            ],
          ),
        ),
      );
    } catch (error) {
      debugPrint('VRent update check unavailable: $error');
    } finally {
      _checking = false;
    }
  }
}

class VrentUpdateGate extends StatefulWidget {
  const VrentUpdateGate({super.key, required this.child});

  final Widget child;

  @override
  State<VrentUpdateGate> createState() => _VrentUpdateGateState();
}

class _VrentUpdateGateState extends State<VrentUpdateGate> {
  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        VrentUpdateService.check(context);
      }
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
