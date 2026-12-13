import 'package:material_ui/material_ui.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../../features/media/widgets/property_cover_image.dart';

import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../models/room.dart';
import 'premium_button.dart';
import 'premium_loading.dart';

class RoomCard extends StatefulWidget {
  final Room room;

  final bool isSaved;

  final VoidCallback onFavorite;

  final VoidCallback onDetails;

  final double? distanceMeters;

  final String? distanceOriginLabel;

  const RoomCard({
    super.key,
    required this.room,
    required this.isSaved,
    required this.onFavorite,
    required this.onDetails,
    this.distanceMeters,
    this.distanceOriginLabel,
  });

  @override
  State<RoomCard> createState() => _RoomCardState();
}

class _RoomCardState extends State<RoomCard> {
  bool _hovered = false;

  Room get room => widget.room;

  bool get _hasDistance {
    final distance = widget.distanceMeters;

    return distance != null && distance.isFinite && distance >= 0;
  }

  String get _formattedDistance {
    final distance = widget.distanceMeters;

    if (distance == null || !distance.isFinite || distance < 0) {
      return '';
    }

    if (distance < 1000) {
      return '${distance.round()} m';
    }

    return '${(distance / 1000).toStringAsFixed(1)} km';
  }

  String get _distanceOrigin {
    final label = widget.distanceOriginLabel?.trim();

    if (label == null || label.isEmpty) {
      return 'From your selected location';
    }

    return 'From $label';
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(
            color: _hovered ? AppColors.gold : AppColors.border,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: _hovered ? 0.3 : 0.12),
              blurRadius: _hovered ? 30 : 15,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(26),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildImage(),

              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(room.type.toUpperCase(), style: AppTheme.eyebrow()),

                    const SizedBox(height: 10),

                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            room.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.editorial(fontSize: 25),
                          ),
                        ),

                        if (room.ownerVerified) ...[
                          const SizedBox(width: 8),
                          const Tooltip(
                            message: 'Verified owner',
                            child: Icon(
                              Icons.verified_rounded,
                              color: AppColors.gold,
                              size: 23,
                            ),
                          ),
                        ],
                      ],
                    ),

                    const SizedBox(height: 10),

                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          color: AppColors.gold,
                          size: 18,
                        ),

                        const SizedBox(width: 6),

                        Expanded(
                          child: Text(
                            room.location,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.sage,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),

                    if (_hasDistance) ...[
                      const SizedBox(height: 12),

                      _buildDistanceIndicator(),
                    ],

                    if (room.nearSchool.isNotEmpty) ...[
                      const SizedBox(height: 8),

                      Row(
                        children: [
                          const Icon(
                            Icons.school_outlined,
                            color: AppColors.sage,
                            size: 18,
                          ),

                          const SizedBox(width: 6),

                          Expanded(
                            child: Text(
                              'Near ${room.nearSchool}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.sage,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],

                    const SizedBox(height: 18),

                    _buildAmenities(),

                    const SizedBox(height: 18),

                    const Divider(),

                    const SizedBox(height: 14),

                    _buildPrice(),

                    const SizedBox(height: 18),

                    SizedBox(
                      width: double.infinity,
                      child: PremiumButton(
                        label: 'Explore property',
                        icon: Icons.arrow_outward_rounded,
                        outlined: true,
                        onPressed: widget.onDetails,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDistanceIndicator() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.elevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.success.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.near_me_outlined,
            color: AppColors.success,
            size: 22,
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$_formattedDistance away',
                  style: const TextStyle(
                    color: AppColors.success,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 4),

                Text(
                  _distanceOrigin,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.sage, fontSize: 11),
                ),

                const SizedBox(height: 3),

                const Text(
                  'Straight-line distance',
                  style: TextStyle(color: AppColors.muted, fontSize: 10),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImage() {
    return AspectRatio(
      aspectRatio: 1.55,
      child: Stack(
        fit: StackFit.expand,
        children: [
          InkWell(
            onTap: widget.onDetails,
            child: room.id.isNotEmpty
                ? PropertyCoverImage(
                    propertyId: room.id,
                    fallbackImageUrl: room.imageUrl,
                    borderRadius: 0,
                  )
                : room.imageUrl.isEmpty
                ? _imagePlaceholder()
                : CachedNetworkImage(
                    imageUrl: room.imageUrl,
                    fit: BoxFit.cover,
                    placeholder: (context, url) {
                      return const PremiumSkeleton(height: 220, radius: 0);
                    },
                    errorWidget: (context, url, error) {
                      return _imagePlaceholder();
                    },
                  ),
          ),

          const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x55000000),
                    Colors.transparent,
                    Color(0x77000000),
                  ],
                ),
              ),
            ),
          ),

          Positioned(top: 14, left: 14, child: _availabilityBadge()),

          Positioned(
            top: 12,
            right: 12,
            child: Material(
              color: AppColors.background.withValues(alpha: 0.85),
              shape: const CircleBorder(),
              child: IconButton(
                tooltip: widget.isSaved
                    ? 'Remove from saved properties'
                    : 'Save property',
                onPressed: widget.onFavorite,
                icon: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: Icon(
                    widget.isSaved
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    key: ValueKey(widget.isSaved),
                    color: widget.isSaved
                        ? AppColors.terracotta
                        : AppColors.ivory,
                  ),
                ),
              ),
            ),
          ),

          if (room.videoUrl.isNotEmpty)
            Positioned(
              bottom: 14,
              left: 14,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.background.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.play_circle_outline,
                      color: AppColors.gold,
                      size: 18,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'Video available',
                      style: TextStyle(color: AppColors.ivory, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _availabilityBadge() {
    final available = room.slotsAvailable > 0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.background.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: available ? AppColors.success : AppColors.error,
            ),
          ),

          const SizedBox(width: 7),

          Text(
            available ? 'Available' : 'Fully occupied',
            style: const TextStyle(
              color: AppColors.ivory,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _imagePlaceholder() {
    return Container(
      decoration: const BoxDecoration(gradient: AppColors.emeraldGradient),
      child: const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.apartment_outlined, color: AppColors.gold, size: 64),

          SizedBox(height: 12),

          Text(
            'Property photo unavailable',
            style: TextStyle(color: AppColors.sage, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildAmenities() {
    if (room.amenities.isEmpty) {
      return const Text(
        'Amenities not specified',
        style: TextStyle(color: AppColors.muted, fontSize: 12),
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: room.amenities.take(3).map((amenity) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.elevated,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            amenity,
            style: const TextStyle(color: AppColors.sage, fontSize: 11),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildPrice() {
    final price = NumberFormat.currency(
      locale: 'en_PH',
      symbol: '₱',
      decimalDigits: 0,
    ).format(room.price);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'MONTHLY RENT',
                style: TextStyle(
                  color: AppColors.muted,
                  fontSize: 10,
                  letterSpacing: 1.4,
                ),
              ),

              const SizedBox(height: 5),

              Text(
                price,
                style: AppTheme.editorial(
                  fontSize: 30,
                  color: AppColors.champagne,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),

        Flexible(
          child: Text(
            '${room.slotsAvailable} spaces left',
            textAlign: TextAlign.end,
            style: const TextStyle(color: AppColors.sage, fontSize: 11),
          ),
        ),
      ],
    );
  }
}
