import 'package:material_ui/material_ui.dart';

class ManagePropertyMediaButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final bool compact;

  const ManagePropertyMediaButton({
    super.key,
    required this.onPressed,
    this.compact = false,
  });

  static const Color _gold = Color(0xFFC6A15B);
  static const Color _forest = Color(0xFF102E25);
  static const Color _sage = Color(0xFFA9BFB1);

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,

      icon: Icon(Icons.perm_media_outlined, size: compact ? 17 : 20),

      label: Text(
        compact ? 'Media' : 'Manage Media',

        style: TextStyle(
          fontSize: compact ? 12 : 14,
          fontWeight: FontWeight.w600,
        ),
      ),

      style: OutlinedButton.styleFrom(
        foregroundColor: _gold,

        backgroundColor: _forest,

        disabledForegroundColor: _sage,

        minimumSize: Size(0, compact ? 38 : 46),

        padding: EdgeInsets.symmetric(
          horizontal: compact ? 12 : 18,
          vertical: 12,
        ),

        side: BorderSide(
          color: onPressed == null
              ? _sage.withValues(alpha: 0.3)
              : _gold.withValues(alpha: 0.6),
        ),

        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
