import 'package:material_ui/material_ui.dart';

import '../config/service_area_config.dart';
import '../data/oroquieta_barangays.dart';

class ServiceAreaPanel extends StatelessWidget {
  const ServiceAreaPanel({super.key});

  static const Color _forest = Color(0xFF102E25);
  static const Color _gold = Color(0xFFC6A15B);
  static const Color _ivory = Color(0xFFF5F1E8);
  static const Color _sage = Color(0xFFA9BFB1);
  static const Color _border = Color(0xFF29483C);
  static const Color _success = Color(0xFF55C995);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _forest,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.location_city_outlined, color: _gold, size: 28),

              SizedBox(width: 12),

              Expanded(
                child: Text(
                  'Oroquieta City only',
                  style: TextStyle(
                    color: _ivory,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),

              Icon(Icons.verified_user_outlined, color: _success),
            ],
          ),

          const SizedBox(height: 12),

          const Text(
            'VRent exclusively supports rental properties '
            'located within Oroquieta City.',
            style: TextStyle(color: _sage, fontSize: 13, height: 1.5),
          ),

          const SizedBox(height: 18),

          _fixedField('Country', ServiceAreaConfig.country),

          _fixedField('Province', ServiceAreaConfig.province),

          _fixedField('City', ServiceAreaConfig.city),

          _fixedField('Postal code', ServiceAreaConfig.postalCode),

          const Divider(color: _border),

          const SizedBox(height: 8),

          Text(
            '${OroquietaBarangays.totalCount} supported barangays',
            style: const TextStyle(
              color: _gold,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _fixedField(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: const TextStyle(color: _sage, fontSize: 12),
            ),
          ),

          Expanded(
            flex: 3,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                color: _ivory,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),

          const SizedBox(width: 10),

          const Icon(Icons.lock_outline, color: _sage, size: 15),
        ],
      ),
    );
  }
}
