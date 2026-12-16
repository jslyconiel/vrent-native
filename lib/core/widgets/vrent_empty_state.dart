import 'package:material_ui/material_ui.dart';

import '../theme/vrent_design.dart';

class VRentEmptyState extends StatelessWidget {
  const VRentEmptyState({
    super.key,
    this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.assetPath,
  });

  final Object? icon; // IconData or null if using assetPath
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String?
  assetPath; // Asset path like 'assets/icons/bell_notifications.png'

  @override
  Widget build(BuildContext context) {
    IconData? iconData;
    ImageProvider? imageProvider;

    final hasAssetPath = assetPath?.isNotEmpty ?? false;
    if (hasAssetPath) {
      imageProvider = AssetImage(assetPath!);
    } else if (icon is IconData) {
      iconData = icon as IconData;
    }

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  color: VRentDesign.elevated,
                  shape: BoxShape.circle,
                  border: Border.all(color: VRentDesign.border),
                ),
                child: imageProvider != null
                    ? Image(image: imageProvider, width: 36, height: 36)
                    : Icon(iconData, size: 36, color: VRentDesign.gold),
              ),
              const SizedBox(height: 24),
              Text(
                title,
                textAlign: TextAlign.center,
                style: VRentDesign.sectionStyle,
              ),
              const SizedBox(height: 12),
              Text(
                message,
                textAlign: TextAlign.center,
                style: VRentDesign.bodyStyle.copyWith(color: VRentDesign.sage),
              ),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: onAction,
                  style: FilledButton.styleFrom(
                    backgroundColor: VRentDesign.gold,
                    foregroundColor: VRentDesign.midnight,
                    minimumSize: const Size(160, 48),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 14,
                    ),
                  ),
                  child: Text(actionLabel!),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
