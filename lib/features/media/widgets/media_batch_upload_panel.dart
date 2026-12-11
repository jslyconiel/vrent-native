import 'package:material_ui/material_ui.dart';

import '../models/media_batch_result.dart';

import 'media_upload_progress_card.dart';

class MediaBatchUploadPanel extends StatelessWidget {
  final MediaBatchResult result;

  final bool isUploading;

  final VoidCallback? onCancel;

  final VoidCallback? onDone;

  const MediaBatchUploadPanel({
    super.key,
    required this.result,
    required this.isUploading,
    this.onCancel,
    this.onDone,
  });

  static const Color _midnight = Color(0xFF081F19);

  static const Color _forest = Color(0xFF102E25);

  static const Color _gold = Color(0xFFC6A15B);

  static const Color _ivory = Color(0xFFF5F1E8);

  static const Color _sage = Color(0xFFA9BFB1);

  static const Color _border = Color(0xFF29483C);

  static const Color _success = Color(0xFF55C995);

  static const Color _danger = Color(0xFFE57373);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),

      decoration: BoxDecoration(
        color: _midnight,

        borderRadius: BorderRadius.circular(24),

        border: Border.all(color: _border),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          const Text(
            'VRENT • CLOUD MEDIA',

            style: TextStyle(
              color: _gold,

              fontSize: 10,

              letterSpacing: 2,

              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 10),

          Text(
            isUploading ? 'Uploading your media' : 'Upload summary',

            style: const TextStyle(
              color: _ivory,

              fontSize: 24,

              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            isUploading
                ? 'Your files are being securely '
                      'transferred and verified.'
                : result.summary,

            style: const TextStyle(color: _sage, fontSize: 13),
          ),

          const SizedBox(height: 20),

          _buildSummary(),

          const SizedBox(height: 20),

          for (final item in result.items)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),

              child: MediaUploadProgressCard(progress: item),
            ),

          const SizedBox(height: 10),

          if (isUploading)
            SizedBox(
              width: double.infinity,

              child: OutlinedButton(
                onPressed: onCancel,

                style: OutlinedButton.styleFrom(
                  foregroundColor: _gold,

                  side: const BorderSide(color: _gold),

                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),

                child: const Text('Stop remaining uploads'),
              ),
            )
          else
            SizedBox(
              width: double.infinity,

              child: ElevatedButton(
                onPressed: onDone,

                style: ElevatedButton.styleFrom(
                  backgroundColor: _gold,

                  foregroundColor: _midnight,

                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),

                child: const Text(
                  'Done',

                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSummary() {
    return Container(
      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(
        color: _forest,

        borderRadius: BorderRadius.circular(16),
      ),

      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _stat(
                  label: 'Completed',

                  value: '${result.completedItems}',

                  color: _success,
                ),
              ),

              Expanded(
                child: _stat(
                  label: 'Failed',

                  value: '${result.failedItems}',

                  color: _danger,
                ),
              ),

              Expanded(
                child: _stat(
                  label: 'Remaining',

                  value: '${result.remainingItems}',

                  color: _gold,
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          ClipRRect(
            borderRadius: BorderRadius.circular(10),

            child: LinearProgressIndicator(
              value: result.overallProgress,

              minHeight: 7,

              backgroundColor: _border,

              valueColor: const AlwaysStoppedAnimation<Color>(_gold),
            ),
          ),

          const SizedBox(height: 8),

          Text(
            '${result.completedItems} of '
            '${result.totalItems} files verified',

            style: const TextStyle(color: _sage, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _stat({
    required String label,
    required String value,
    required Color color,
  }) {
    return Column(
      children: [
        Text(
          value,

          style: TextStyle(
            color: color,

            fontSize: 25,

            fontWeight: FontWeight.w600,
          ),
        ),

        const SizedBox(height: 4),

        Text(label, style: const TextStyle(color: _sage, fontSize: 11)),
      ],
    );
  }
}
