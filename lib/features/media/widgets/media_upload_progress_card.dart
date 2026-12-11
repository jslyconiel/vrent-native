import 'package:material_ui/material_ui.dart';

import '../models/media_upload_progress.dart';

class MediaUploadProgressCard extends StatelessWidget {
  final MediaUploadProgress progress;

  const MediaUploadProgressCard({super.key, required this.progress});

  static const Color _forest = Color(0xFF102E25);

  static const Color _gold = Color(0xFFC6A15B);

  static const Color _ivory = Color(0xFFF5F1E8);

  static const Color _sage = Color(0xFFA9BFB1);

  static const Color _border = Color(0xFF29483C);

  static const Color _success = Color(0xFF55C995);

  static const Color _danger = Color(0xFFE57373);

  Color get _accent {
    if (progress.isCompleted) {
      return _success;
    }

    if (progress.isFailed) {
      return _danger;
    }

    if (progress.isCancelled) {
      return _sage;
    }

    return _gold;
  }

  IconData get _statusIcon {
    switch (progress.stage) {
      case MediaUploadStage.completed:
        return Icons.check_circle_outline;

      case MediaUploadStage.failed:
        return Icons.error_outline;

      case MediaUploadStage.cancelled:
        return Icons.cancel_outlined;

      case MediaUploadStage.verifying:
        return Icons.verified_user_outlined;

      case MediaUploadStage.uploading:
        return Icons.cloud_upload_outlined;

      default:
        return Icons.schedule;
    }
  }

  double? get _indicatorValue {
    if (progress.stage == MediaUploadStage.uploading &&
        progress.bytesSent == 0) {
      return null;
    }

    return progress.displayProgress;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),

      decoration: BoxDecoration(
        color: _forest,

        borderRadius: BorderRadius.circular(18),

        border: Border.all(color: _border),
      ),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          _buildThumbnail(),

          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(
                  progress.media.fileName,

                  maxLines: 1,

                  overflow: TextOverflow.ellipsis,

                  style: const TextStyle(
                    color: _ivory,

                    fontSize: 14,

                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(height: 5),

                Text(
                  progress.media.formattedFileSize,

                  style: const TextStyle(color: _sage, fontSize: 12),
                ),

                const SizedBox(height: 12),

                Row(
                  children: [
                    Icon(_statusIcon, color: _accent, size: 15),

                    const SizedBox(width: 6),

                    Expanded(
                      child: Text(
                        progress.stage.label,

                        style: TextStyle(
                          color: _accent,

                          fontSize: 11,

                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),

                    if (progress.isCompleted)
                      Text(
                        '100%',

                        style: TextStyle(
                          color: _accent,

                          fontSize: 12,

                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),

                const SizedBox(height: 8),

                ClipRRect(
                  borderRadius: BorderRadius.circular(8),

                  child: LinearProgressIndicator(
                    value: _indicatorValue,

                    minHeight: 5,

                    backgroundColor: _border,

                    valueColor: AlwaysStoppedAnimation<Color>(_accent),
                  ),
                ),

                if (progress.errorMessage != null) ...[
                  const SizedBox(height: 8),

                  Text(
                    progress.errorMessage!,

                    style: TextStyle(color: _accent, fontSize: 11),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildThumbnail() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),

      child: Image.memory(
        progress.media.bytes,

        width: 82,

        height: 82,

        fit: BoxFit.cover,

        cacheWidth: 180,

        errorBuilder: (context, error, stackTrace) {
          return Container(
            width: 82,

            height: 82,

            color: _border,

            child: const Icon(Icons.image_outlined, color: _sage),
          );
        },
      ),
    );
  }
}
