import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'features/maps/services/property_address_validator.dart';
import 'features/maps/widgets/oroquieta_barangay_field.dart';
import 'features/maps/widgets/service_area_panel.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  runApp(const OroquietaAddressPreviewApp());
}

class OroquietaAddressPreviewApp extends StatelessWidget {
  const OroquietaAddressPreviewApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'VRent Oroquieta Address',
      theme: AppTheme.dark,
      home: const AddressPreviewScreen(),
    );
  }
}

class AddressPreviewScreen extends StatefulWidget {
  const AddressPreviewScreen({super.key});

  @override
  State<AddressPreviewScreen> createState() => _AddressPreviewScreenState();
}

class _AddressPreviewScreenState extends State<AddressPreviewScreen> {
  final TextEditingController _streetController = TextEditingController();

  final PropertyAddressValidator _validator = const PropertyAddressValidator();

  String _barangay = '';

  String? _barangayError;

  String? _streetError;

  String? _formattedAddress;

  @override
  void dispose() {
    _streetController.dispose();
    super.dispose();
  }

  void _validateAddress() {
    final barangayError = _validator.validateBarangay(_barangay);

    final streetError = _validator.validateStreet(_streetController.text);

    setState(() {
      _barangayError = barangayError;
      _streetError = streetError;
      _formattedAddress = null;

      if (barangayError == null && streetError == null) {
        _formattedAddress = _validator.buildAddress(
          street: _streetController.text,
          barangay: _barangay,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF081F19),
      appBar: AppBar(title: const Text('Property Address')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 700),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const ServiceAreaPanel(),

                  const SizedBox(height: 24),

                  OroquietaBarangayField(
                    value: _barangay,
                    errorText: _barangayError,
                    onChanged: (value) {
                      setState(() {
                        _barangay = value;
                        _barangayError = null;
                        _formattedAddress = null;
                      });
                    },
                  ),

                  const SizedBox(height: 20),

                  TextField(
                    controller: _streetController,
                    maxLength: 250,
                    maxLines: 2,
                    onChanged: (_) {
                      setState(() {
                        _streetError = null;
                        _formattedAddress = null;
                      });
                    },
                    decoration: InputDecoration(
                      labelText: 'Street / House number',
                      hintText: 'Enter property address',
                      errorText: _streetError,
                      prefixIcon: const Icon(Icons.home_outlined),
                    ),
                  ),

                  const SizedBox(height: 20),

                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _validateAddress,
                      icon: const Icon(Icons.check_circle_outline),
                      label: const Text('Validate address'),
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(0, 50),
                        backgroundColor: const Color(0xFFC6A15B),
                        foregroundColor: const Color(0xFF081F19),
                      ),
                    ),
                  ),

                  if (_formattedAddress != null) ...[
                    const SizedBox(height: 20),

                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: const Color(0xFF102E25),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFF55C995)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Valid address format',
                            style: TextStyle(
                              color: Color(0xFF55C995),
                              fontWeight: FontWeight.w700,
                            ),
                          ),

                          const SizedBox(height: 10),

                          Text(
                            _formattedAddress!,
                            style: const TextStyle(
                              color: Color(0xFFF5F1E8),
                              height: 1.5,
                            ),
                          ),

                          const SizedBox(height: 10),

                          const Text(
                            'Map location verification is separate.',
                            style: TextStyle(
                              color: Color(0xFFA9BFB1),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
