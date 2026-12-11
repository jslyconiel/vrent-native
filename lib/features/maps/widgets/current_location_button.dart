import 'package:material_ui/material_ui.dart';

class CurrentLocationButton extends StatelessWidget {
  const CurrentLocationButton({
    super.key,
    required this.onPressed,
    this.loading = false,
    this.enabled = true,
    this.compact = false,
  });

  final VoidCallback? onPressed;

  final bool loading;

  final bool enabled;

  final bool compact;

  static const Color _forest = Color(0xFF102E25);

  static const Color _gold = Color(0xFFC6A15B);

  static const Color _midnight = Color(0xFF081F19);

  @override
  Widget build(BuildContext context) {
    final canPress = enabled && !loading && onPressed != null;

    if (compact) {
      return Material(
        color: _forest,
        borderRadius: BorderRadius.circular(12),
        elevation: 4,
        child: IconButton(
          tooltip: 'Use my current location',
          onPressed: canPress ? onPressed : null,
          icon: loading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: _gold,
                  ),
                )
              : const Icon(Icons.my_location, color: _gold),
        ),
      );
    }

    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: canPress ? onPressed : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: _gold,
          foregroundColor: _midnight,
          minimumSize: const Size(0, 54),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        icon: loading
            ? const SizedBox(
                width: 19,
                height: 19,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: _midnight,
                ),
              )
            : const Icon(Icons.my_location),
        label: Text(
          loading ? 'Finding your location...' : 'Use my current location',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}
