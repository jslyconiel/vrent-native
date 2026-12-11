import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

class PropertyPriceMarker extends StatelessWidget {
  const PropertyPriceMarker({
    super.key,
    required this.price,
    required this.onTap,
    this.selected = false,
    this.available = true,
  });

  final double price;
  final VoidCallback onTap;
  final bool selected;
  final bool available;

  static const Color _forest = Color(0xFF102E25);
  static const Color _gold = Color(0xFFC6A15B);
  static const Color _ivory = Color(0xFFF5F1E8);
  static const Color _midnight = Color(0xFF081F19);
  static const Color _sage = Color(0xFFA9BFB1);

  String get formattedPrice {
    if (!price.isFinite || price <= 0) {
      return 'N/A';
    }

    return NumberFormat.currency(
      locale: 'en_PH',
      symbol: '₱',
      decimalDigits: 0,
    ).format(price);
  }

  @override
  Widget build(BuildContext context) {
    final background = selected
        ? _gold
        : available
        ? _forest
        : const Color(0xFF52645B);

    final foreground = selected
        ? _midnight
        : available
        ? _ivory
        : _sage;

    return Semantics(
      button: true,
      selected: selected,
      label:
          '$formattedPrice per month, '
          '${available ? 'available' : 'unavailable'}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: selected ? _ivory : _gold,
                width: selected ? 2 : 1,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 8,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                formattedPrice,
                maxLines: 1,
                style: TextStyle(
                  color: foreground,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
