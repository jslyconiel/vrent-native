import 'package:material_ui/material_ui.dart';

import '../models/location_result.dart';
import '../models/location_status.dart';

class LocationStatusPanel extends StatelessWidget {
  const LocationStatusPanel({
    super.key,
    required this.result,
    this.onRetry,
    this.onOpenSettings,
    this.onManualSelection,
  });

  final LocationResult result;

  final VoidCallback? onRetry;

  final VoidCallback? onOpenSettings;

  final VoidCallback? onManualSelection;

  static const Color _forest = Color(0xFF102E25);

  static const Color _gold = Color(0xFFC6A15B);

  static const Color _ivory = Color(0xFFF5F1E8);

  static const Color _sage = Color(0xFFA9BFB1);

  static const Color _success = Color(0xFF55C995);

  static const Color _warning = Color(0xFFE6B85C);

  Color get _statusColor {
    if (result.isSuccess) {
      return _success;
    }

    if (result.isLoading || result.status == LocationStatus.idle) {
      return _gold;
    }

    return _warning;
  }

  IconData get _statusIcon {
    if (result.isSuccess) {
      return Icons.location_on;
    }

    if (result.status == LocationStatus.serviceDisabled) {
      return Icons.location_disabled;
    }

    if (result.status == LocationStatus.permissionDenied ||
        result.status == LocationStatus.permissionDeniedForever) {
      return Icons.lock_outline;
    }

    return Icons.my_location;
  }

  @override
  Widget build(BuildContext context) {
    final location = result.location;

    final showRetry =
        !result.isLoading &&
        !result.isSuccess &&
        result.status != LocationStatus.idle &&
        onRetry != null;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _forest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF29483C)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: _statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: result.isLoading
                    ? Center(
                        child: SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            color: _statusColor,
                            strokeWidth: 2,
                          ),
                        ),
                      )
                    : Icon(_statusIcon, color: _statusColor),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  result.title,
                  style: const TextStyle(
                    color: _ivory,
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          Text(
            result.message,
            style: const TextStyle(color: _sage, height: 1.5),
          ),

          if (result.isSuccess && location != null) ...[
            const Divider(height: 30, color: Color(0xFF29483C)),

            _detail('Latitude', location.latitude.toStringAsFixed(6)),

            _detail('Longitude', location.longitude.toStringAsFixed(6)),

            _detail('Accuracy', location.formattedAccuracy),

            _detail('GPS quality', location.accuracyLabel),

            if (location.hasLowAccuracy) ...[
              const SizedBox(height: 12),

              const Text(
                'Your location may be approximate. '
                'Move to an open area or adjust '
                'the location manually.',
                style: TextStyle(color: _warning, fontSize: 12),
              ),
            ],
          ],

          if (showRetry ||
              onManualSelection != null ||
              (result.status.requiresSettings && onOpenSettings != null)) ...[
            const SizedBox(height: 16),

            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                if (showRetry)
                  OutlinedButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Try again'),
                  ),

                if (result.status.requiresSettings && onOpenSettings != null)
                  OutlinedButton.icon(
                    onPressed: onOpenSettings,
                    icon: const Icon(Icons.settings),
                    label: const Text('Open settings'),
                  ),

                if (onManualSelection != null)
                  TextButton(
                    onPressed: onManualSelection,
                    child: const Text('Choose manually'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _detail(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: const TextStyle(color: _sage)),
          ),

          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                color: _ivory,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
