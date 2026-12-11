import 'package:material_ui/material_ui.dart';

import '../../core/theme/premium_tokens.dart';

class PremiumButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool loading;
  final bool outlined;

  const PremiumButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.outlined = false,
  });

  @override
  State<PremiumButton> createState() => _PremiumButtonState();
}

class _PremiumButtonState extends State<PremiumButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null && !widget.loading;

    final foreground = widget.outlined
        ? PremiumTokens.gold
        : PremiumTokens.midnight;

    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) {
        setState(() => _hovered = true);
      },
      onExit: (_) {
        setState(() => _hovered = false);
      },
      child: AnimatedScale(
        scale: _hovered && enabled ? 1.025 : 1,
        duration: PremiumTokens.fast,
        child: AnimatedOpacity(
          opacity: enabled ? 1 : 0.5,
          duration: PremiumTokens.fast,
          child: Container(
            decoration: BoxDecoration(
              gradient: widget.outlined ? null : PremiumTokens.goldGradient,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: PremiumTokens.gold),
              boxShadow: _hovered && enabled ? PremiumTokens.goldGlow : null,
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(18),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: enabled ? widget.onPressed : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 18,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.loading)
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: foreground,
                          ),
                        )
                      else if (widget.icon != null)
                        Icon(widget.icon, color: foreground, size: 20),
                      if (widget.icon != null || widget.loading)
                        const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          widget.label,
                          style: TextStyle(
                            color: foreground,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
