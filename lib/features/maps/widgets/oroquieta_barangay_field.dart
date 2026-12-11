import 'package:material_ui/material_ui.dart';

import '../data/oroquieta_barangays.dart';

class OroquietaBarangayField extends StatelessWidget {
  const OroquietaBarangayField({
    super.key,
    required this.value,
    required this.onChanged,
    this.enabled = true,
    this.errorText,
  });

  final String value;
  final ValueChanged<String> onChanged;
  final bool enabled;
  final String? errorText;

  static const Color _forest = Color(0xFF102E25);
  static const Color _gold = Color(0xFFC6A15B);
  static const Color _ivory = Color(0xFFF5F1E8);
  static const Color _sage = Color(0xFFA9BFB1);
  static const Color _border = Color(0xFF29483C);
  static const Color _danger = Color(0xFFE57373);

  Future<void> _openPicker(BuildContext context) async {
    if (!enabled) return;

    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _forest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _BarangayPickerSheet(
        selected: OroquietaBarangays.canonicalName(value),
      ),
    );

    if (!context.mounted || result == null) {
      return;
    }

    onChanged(result);
  }

  @override
  Widget build(BuildContext context) {
    final selected = OroquietaBarangays.canonicalName(value);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Barangay *',
          style: TextStyle(
            color: _ivory,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),

        const SizedBox(height: 8),

        Material(
          color: _forest,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: enabled ? () => _openPicker(context) : null,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: errorText != null ? _danger : _border,
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.location_on_outlined,
                    color: _gold,
                    size: 21,
                  ),

                  const SizedBox(width: 12),

                  Expanded(
                    child: Text(
                      selected ?? 'Select barangay',
                      style: TextStyle(
                        color: selected == null ? _sage : _ivory,
                        fontSize: 14,
                      ),
                    ),
                  ),

                  Icon(
                    enabled ? Icons.keyboard_arrow_down : Icons.lock_outline,
                    color: _sage,
                  ),
                ],
              ),
            ),
          ),
        ),

        if (errorText != null) ...[
          const SizedBox(height: 6),

          Text(
            errorText!,
            style: const TextStyle(color: _danger, fontSize: 12),
          ),
        ],
      ],
    );
  }
}

class _BarangayPickerSheet extends StatefulWidget {
  const _BarangayPickerSheet({required this.selected});

  final String? selected;

  @override
  State<_BarangayPickerSheet> createState() => _BarangayPickerSheetState();
}

class _BarangayPickerSheetState extends State<_BarangayPickerSheet> {
  static const Color _forest = Color(0xFF102E25);
  static const Color _gold = Color(0xFFC6A15B);
  static const Color _ivory = Color(0xFFF5F1E8);
  static const Color _sage = Color(0xFFA9BFB1);
  static const Color _border = Color(0xFF29483C);

  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final barangays = OroquietaBarangays.search(_searchController.text);

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: FractionallySizedBox(
          heightFactor: 0.85,
          child: Column(
            children: [
              const SizedBox(height: 12),

              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: _sage,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),

              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Select barangay',
                            style: TextStyle(
                              color: _ivory,
                              fontSize: 24,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),

                        IconButton(
                          tooltip: 'Close',
                          onPressed: () {
                            Navigator.pop(context);
                          },
                          icon: const Icon(Icons.close, color: _sage),
                        ),
                      ],
                    ),

                    const Text(
                      'Oroquieta City, Misamis Occidental',
                      style: TextStyle(color: _gold, fontSize: 12),
                    ),

                    const SizedBox(height: 18),

                    TextField(
                      controller: _searchController,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: 'Search barangay...',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: IconButton(
                          tooltip: 'Clear search',
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                          icon: const Icon(Icons.close),
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),

                    Text(
                      '${barangays.length} of '
                      '${OroquietaBarangays.totalCount} barangays',
                      style: const TextStyle(color: _sage, fontSize: 12),
                    ),
                  ],
                ),
              ),

              const Divider(height: 1, color: _border),

              Expanded(
                child: barangays.isEmpty
                    ? const Center(
                        child: Text(
                          'No matching barangay.',
                          style: TextStyle(color: _sage),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: barangays.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 6),
                        itemBuilder: (context, index) {
                          final barangay = barangays[index];

                          final selected = widget.selected == barangay;

                          return Material(
                            color: selected ? const Color(0xFF193D31) : _forest,
                            borderRadius: BorderRadius.circular(12),
                            child: ListTile(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              leading: Icon(
                                Icons.location_on_outlined,
                                color: selected ? _gold : _sage,
                              ),
                              title: Text(
                                barangay,
                                style: TextStyle(
                                  color: selected ? _gold : _ivory,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w400,
                                ),
                              ),
                              trailing: selected
                                  ? const Icon(Icons.check_circle, color: _gold)
                                  : const Icon(
                                      Icons.chevron_right,
                                      color: _sage,
                                    ),
                              onTap: () {
                                Navigator.pop(context, barangay);
                              },
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
