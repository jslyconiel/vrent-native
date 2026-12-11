import 'package:material_ui/material_ui.dart';

import '../models/location_verification_status.dart';
import '../services/location_verification_api.dart';
import 'location_verification_badge.dart';

class PropertyLocationVerificationPanel extends StatefulWidget {
  const PropertyLocationVerificationPanel({
    super.key,
    required this.propertyId,
    this.enabled = true,
    this.onVerified,
  });

  final String propertyId;

  final bool enabled;

  final VoidCallback? onVerified;

  @override
  State<PropertyLocationVerificationPanel> createState() =>
      _PropertyLocationVerificationPanelState();
}

class _PropertyLocationVerificationPanelState
    extends State<PropertyLocationVerificationPanel> {
  static const _midnight = Color(0xFF081F19);
  static const _forest = Color(0xFF102E25);
  static const _gold = Color(0xFFC6A15B);
  static const _ivory = Color(0xFFF5F1E8);
  static const _sage = Color(0xFFA9BFB1);
  static const _border = Color(0xFF29483C);
  static const _danger = Color(0xFFE57373);

  final _api = LocationVerificationApi();

  PropertyLocationVerification? _verification;

  bool _loading = false;

  bool _verifying = false;

  String? _error;

  int _revision = 0;

  bool get _busy => _loading || _verifying;

  @override
  void initState() {
    super.initState();

    if (widget.enabled) {
      _loadStatus();
    }
  }

  @override
  void didUpdateWidget(covariant PropertyLocationVerificationPanel oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.propertyId != widget.propertyId ||
        oldWidget.enabled != widget.enabled) {
      _revision++;

      _verification = null;
      _loading = false;
      _verifying = false;
      _error = null;

      if (widget.enabled) {
        _loadStatus();
      }
    }
  }

  Future<void> _loadStatus() async {
    if (_busy || !widget.enabled) return;

    final revision = ++_revision;

    setState(() {
      _loading = true;
      _verification = null;
      _error = null;
    });

    try {
      final result = await _api.getStatus(widget.propertyId);

      if (!mounted || revision != _revision) {
        return;
      }

      setState(() {
        _verification = result;
      });
    } catch (error) {
      if (!mounted || revision != _revision) {
        return;
      }

      setState(() {
        _error = error is LocationVerificationException
            ? error.message
            : 'Unable to retrieve verification status.';
      });
    } finally {
      if (mounted && revision == _revision) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _verifyLocation() async {
    if (_busy ||
        !widget.enabled ||
        _verification?.canRequestVerification != true) {
      return;
    }

    final revision = ++_revision;

    setState(() {
      _verifying = true;
      _error = null;
    });

    try {
      final result = await _api.verify(widget.propertyId);

      if (!mounted || revision != _revision) {
        return;
      }

      setState(() {
        _verification = result;
      });

      if (result.isVerified) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Property location verified successfully.'),
          ),
        );

        widget.onVerified?.call();
      }
    } catch (error) {
      if (!mounted || revision != _revision) {
        return;
      }

      setState(() {
        _verification = null;

        _error = error is LocationVerificationException
            ? error.message
            : 'Unable to verify property location.';
      });
    } finally {
      if (mounted && revision == _revision) {
        setState(() => _verifying = false);
      }
    }
  }

  @override
  void dispose() {
    _revision++;

    _api.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final verification = _verification;

    final status = verification?.status ?? LocationVerificationStatus.unknown;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _forest,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: _gold.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.verified_user_outlined,
                  color: _gold,
                  size: 26,
                ),
              ),

              const SizedBox(width: 14),

              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Location verification',
                      style: TextStyle(
                        color: _ivory,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),

                    SizedBox(height: 5),

                    Text(
                      'Oroquieta City, Misamis Occidental',
                      style: TextStyle(color: _sage, fontSize: 11),
                    ),
                  ],
                ),
              ),

              IconButton(
                tooltip: 'Refresh verification status',
                onPressed: _busy || !widget.enabled ? null : _loadStatus,
                icon: const Icon(Icons.refresh_rounded, color: _gold),
              ),
            ],
          ),

          const SizedBox(height: 18),

          const Divider(color: _border),

          const SizedBox(height: 16),

          if (_loading)
            const LinearProgressIndicator(
              color: _gold,
              backgroundColor: _border,
            )
          else
            LocationVerificationBadge(status: status),

          const SizedBox(height: 14),

          Text(
            _loading ? 'Retrieving verification status...' : status.description,
            style: const TextStyle(color: _sage, fontSize: 13, height: 1.6),
          ),

          if (_error != null) ...[
            const SizedBox(height: 16),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _danger.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _error!,
                style: const TextStyle(
                  color: _danger,
                  fontSize: 12,
                  height: 1.5,
                ),
              ),
            ),
          ],

          if (verification?.isVerified == true &&
              verification!.boundaryVersion.isNotEmpty) ...[
            const SizedBox(height: 12),

            Text(
              'Boundary version: '
              '${verification.boundaryVersion}',
              style: const TextStyle(color: _sage, fontSize: 11),
            ),
          ],

          const SizedBox(height: 20),

          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              onPressed:
                  widget.enabled &&
                      !_busy &&
                      verification?.canRequestVerification == true
                  ? _verifyLocation
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: _gold,
                foregroundColor: _midnight,
                disabledBackgroundColor: _border,
                disabledForegroundColor: _sage,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: _verifying
                  ? const SizedBox(
                      width: 17,
                      height: 17,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: _sage,
                      ),
                    )
                  : Icon(
                      verification?.isVerified == true
                          ? Icons.verified_outlined
                          : Icons.shield_outlined,
                    ),
              label: Text(
                _verifying
                    ? 'Verifying location...'
                    : verification?.isVerified == true
                    ? 'Location verified'
                    : status == LocationVerificationStatus.unavailable
                    ? 'Verification unavailable'
                    : 'Verify property location',
              ),
            ),
          ),

          const SizedBox(height: 14),

          const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline, color: _gold, size: 17),

              SizedBox(width: 8),

              Expanded(
                child: Text(
                  'Verification checks your saved '
                  'property location against the supported '
                  'service area. It does not automatically '
                  'publish your property.',
                  style: TextStyle(color: _sage, fontSize: 11, height: 1.5),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
