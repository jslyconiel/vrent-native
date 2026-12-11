import 'package:material_ui/material_ui.dart';

import '../models/property_media.dart';

class PropertyMediaStatusBadge extends StatelessWidget {
  final PropertyMediaStatus status;

  const PropertyMediaStatusBadge({super.key, required this.status});

  Color get _color {
    switch (status) {
      case PropertyMediaStatus.ready:
        return const Color(0xFF55C995);

      case PropertyMediaStatus.pending:
        return const Color(0xFFE6B85C);

      case PropertyMediaStatus.processing:
        return const Color(0xFFC6A15B);

      case PropertyMediaStatus.failed:
        return const Color(0xFFE57373);

      case PropertyMediaStatus.deleting:
      case PropertyMediaStatus.deleted:
        return const Color(0xFFA9BFB1);
    }
  }

  IconData get _icon {
    switch (status) {
      case PropertyMediaStatus.ready:
        return Icons.check_circle_outline;

      case PropertyMediaStatus.pending:
        return Icons.schedule;

      case PropertyMediaStatus.processing:
        return Icons.sync;

      case PropertyMediaStatus.failed:
        return Icons.error_outline;

      case PropertyMediaStatus.deleting:
        return Icons.delete_outline;

      case PropertyMediaStatus.deleted:
        return Icons.remove_circle_outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),

      decoration: BoxDecoration(
        color: _color.withValues(alpha: 0.12),

        borderRadius: BorderRadius.circular(20),

        border: Border.all(color: _color.withValues(alpha: 0.24)),
      ),

      child: Row(
        mainAxisSize: MainAxisSize.min,

        children: [
          Icon(_icon, color: _color, size: 13),

          const SizedBox(width: 5),

          Text(
            status.label,

            style: TextStyle(
              color: _color,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
