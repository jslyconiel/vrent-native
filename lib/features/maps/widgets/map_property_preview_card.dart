import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

class MapPropertyPreviewCard extends StatelessWidget {
  const MapPropertyPreviewCard({
    super.key,
    required this.title,
    required this.propertyType,
    required this.location,
    required this.price,
    required this.availableSlots,
    required this.onViewDetails,
    this.onClose,
    this.photograph,
    this.ownerVerified = false,
  });

  final String title;
  final String propertyType;
  final String location;
  final double price;
  final int availableSlots;
  final bool ownerVerified;
  final Widget? photograph;
  final VoidCallback onViewDetails;
  final VoidCallback? onClose;

  static const Color _forest = Color(0xFF102E25);
  static const Color _gold = Color(0xFFC6A15B);
  static const Color _ivory = Color(0xFFF5F1E8);
  static const Color _sage = Color(0xFFA9BFB1);
  static const Color _midnight = Color(0xFF081F19);
  static const Color _success = Color(0xFF55C995);
  static const Color _border = Color(0xFF29483C);

  String get _formattedPrice {
    if (!price.isFinite || price <= 0) {
      return 'Price unavailable';
    }

    return NumberFormat.currency(
      locale: 'en_PH',
      symbol: '₱',
      decimalDigits: 0,
    ).format(price);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _forest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
        boxShadow: const [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 20,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  width: 100,
                  height: 120,
                  child:
                      photograph ??
                      const ColoredBox(
                        color: _midnight,
                        child: Center(
                          child: Icon(
                            Icons.apartment_outlined,
                            color: _gold,
                            size: 36,
                          ),
                        ),
                      ),
                ),
              ),

              const SizedBox(width: 14),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      propertyType.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _gold,
                        fontSize: 10,
                        letterSpacing: 1,
                        fontWeight: FontWeight.w700,
                      ),
                    ),

                    const SizedBox(height: 6),

                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _ivory,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),

                    const SizedBox(height: 6),

                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          color: _sage,
                          size: 15,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            location,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: _sage, fontSize: 12),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 8),

                    Text(
                      '$_formattedPrice / month',
                      style: const TextStyle(
                        color: _gold,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),

              if (onClose != null)
                IconButton(
                  tooltip: 'Close property preview',
                  onPressed: onClose,
                  icon: const Icon(Icons.close, color: _sage, size: 20),
                ),
            ],
          ),

          const SizedBox(height: 14),

          Wrap(
            spacing: 14,
            runSpacing: 8,
            children: [
              _badge(
                availableSlots > 0
                    ? Icons.check_circle_outline
                    : Icons.event_busy_outlined,
                availableSlots > 0
                    ? '$availableSlots spaces available'
                    : 'Currently unavailable',
                availableSlots > 0 ? _success : _sage,
              ),

              if (ownerVerified)
                _badge(Icons.verified_outlined, 'Verified owner', _gold),
            ],
          ),

          const SizedBox(height: 16),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: onViewDetails,
              style: ElevatedButton.styleFrom(
                backgroundColor: _gold,
                foregroundColor: _midnight,
                minimumSize: const Size(0, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.arrow_forward),
              label: const Text(
                'View property details',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _badge(IconData icon, String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 15),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
