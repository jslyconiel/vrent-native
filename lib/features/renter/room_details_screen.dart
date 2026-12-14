import '../messaging/config/messaging_config.dart';
import '../messaging/widgets/property_message_section.dart';
import '../maps/widgets/property_neighborhood_section.dart';
import '../maps/widgets/property_directions_panel.dart';
import '../maps/models/geo_point.dart';

import 'package:firebase_auth/firebase_auth.dart';

import 'booking_application_screen.dart';

import 'package:material_ui/material_ui.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import 'package:vrent/features/media/widgets/property_media_section.dart';

import '../../core/theme/app_theme.dart';
import '../../models/room.dart';
import '../../shared/widgets/premium_background.dart';
import '../../shared/widgets/premium_button.dart';
import '../../shared/widgets/glass_panel.dart';
import '../../shared/widgets/premium_loading.dart';

class RoomDetailsScreen extends StatelessWidget {
  final Room room;

  Future<void> _openBookingApplication(
    BuildContext context,
    Room selectedRoom,
  ) async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null || !user.emailVerified) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please sign in and verify your email first.'),
        ),
      );

      return;
    }

    if (!selectedRoom.isPublished ||
        selectedRoom.isRestricted ||
        selectedRoom.slotsAvailable <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This property is currently unavailable.'),
        ),
      );

      return;
    }

    final submitted = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => BookingApplicationScreen(room: selectedRoom),
      ),
    );

    if (!context.mounted) return;

    if (submitted == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Rental application submitted successfully.'),
        ),
      );
    }
  }

  const RoomDetailsScreen({super.key, required this.room});

  String get _price {
    return NumberFormat.currency(
      locale: 'en_PH',
      symbol: '₱',
      decimalDigits: 0,
    ).format(room.price);
  }

  bool get _available => room.slotsAvailable > 0;

  String _formatAvailableFrom(String value) {
    final date = DateTime.tryParse(value);

    return date == null
        ? (value.trim().isEmpty ? 'Not specified' : value)
        : DateFormat('MMM d, yyyy').format(date);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PremiumBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final desktop = constraints.maxWidth >= 1000;

              return Column(
                children: [
                  _header(context),

                  Expanded(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.all(desktop ? 36 : 18),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1400),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _gallery(context, desktop),

                              const SizedBox(height: 30),

                              if (desktop)
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      flex: 7,
                                      child: _propertyContent(),
                                    ),

                                    const SizedBox(width: 28),

                                    Expanded(
                                      flex: 4,
                                      child: Column(
                                        children: [
                                          _rentalCard(context),

                                          const SizedBox(height: 24),

                                          _ownerCard(),
                                        ],
                                      ),
                                    ),
                                  ],
                                )
                              else ...[
                                _propertyContent(),

                                const SizedBox(height: 24),

                                _rentalCard(context),

                                const SizedBox(height: 24),

                                _ownerCard(),
                              ],

                              const SizedBox(height: 32),

                              Text(
                                'VRENT · THE LIVING COLLECTION',
                                textAlign: TextAlign.center,
                                style: AppTheme.eyebrow(color: AppColors.muted),
                              ),

                              const SizedBox(height: 20),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  if (!desktop) _bottomBar(context),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          Material(
            color: AppColors.elevated,
            borderRadius: BorderRadius.circular(15),
            child: IconButton(
              tooltip: 'Back to properties',
              onPressed: () => Navigator.maybePop(context),
              icon: const Icon(Icons.arrow_back_rounded, color: AppColors.gold),
            ),
          ),

          const SizedBox(width: 16),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('THE LIVING COLLECTION', style: AppTheme.eyebrow()),

                const SizedBox(height: 5),

                Text(
                  'Property details',
                  style: AppTheme.editorial(fontSize: 23),
                ),
              ],
            ),
          ),

          const Icon(Icons.apartment_outlined, color: AppColors.gold, size: 27),
        ],
      ),
    );
  }

  Widget _propertyImage() {
    if (room.imageUrl.isEmpty) {
      return _imagePlaceholder();
    }

    return CachedNetworkImage(
      imageUrl: room.imageUrl,
      fit: BoxFit.cover,
      placeholder: (context, url) {
        return const PremiumSkeleton(height: 400, radius: 0);
      },
      errorWidget: (context, url, error) {
        return _imagePlaceholder();
      },
    );
  }

  Widget _imagePlaceholder() {
    return Container(
      decoration: const BoxDecoration(gradient: AppColors.emeraldGradient),
      child: const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.apartment_outlined, color: AppColors.gold, size: 80),

          SizedBox(height: 14),

          Text(
            'Property photograph unavailable',
            style: TextStyle(color: AppColors.sage, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _gallery(BuildContext context, bool desktop) {
    return SizedBox(
      height: desktop ? 480 : 310,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Stack(
          fit: StackFit.expand,
          children: [
            _propertyImage(),

            PropertyMediaSection(
              key: ValueKey(room.id),
              propertyId: room.id,
              fallbackImageUrl: room.imageUrl,
              galleryHeight: 320,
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
                      Color(0xEE081F19),
                    ],
                    stops: [0, 0.4, 1],
                  ),
                ),
              ),
            ),

            Positioned(top: 18, left: 18, child: _availabilityBadge()),

            if (room.imageUrl.isNotEmpty)
              Positioned(
                top: 18,
                right: 18,
                child: Material(
                  color: AppColors.background.withValues(alpha: 0.85),
                  shape: const CircleBorder(),
                  child: IconButton(
                    tooltip: 'View full photograph',
                    onPressed: () => _openPhoto(context),
                    icon: const Icon(
                      Icons.fullscreen_rounded,
                      color: AppColors.ivory,
                    ),
                  ),
                ),
              ),

            Positioned(
              bottom: 24,
              left: 24,
              right: 24,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(room.type.toUpperCase(), style: AppTheme.eyebrow()),

                  const SizedBox(height: 10),

                  Text(
                    room.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.editorial(fontSize: desktop ? 48 : 30),
                  ),

                  const SizedBox(height: 12),

                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        color: AppColors.gold,
                        size: 19,
                      ),

                      const SizedBox(width: 7),

                      Expanded(
                        child: Text(
                          room.location,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.champagne,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ).animate().fadeIn(duration: 500.ms);
  }

  Widget _availabilityBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.background.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _available ? AppColors.success : AppColors.error,
            ),
          ),

          const SizedBox(width: 8),

          Text(
            _available ? 'Available' : 'Fully occupied',
            style: const TextStyle(
              color: AppColors.ivory,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  void _openPhoto(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: AppColors.background,
          insetPadding: const EdgeInsets.all(18),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100, maxHeight: 750),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          room.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.editorial(fontSize: 22),
                        ),
                      ),

                      IconButton(
                        tooltip: 'Close photograph',
                        onPressed: () {
                          Navigator.pop(dialogContext);
                        },
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: InteractiveViewer(
                    minScale: 1,
                    maxScale: 4,
                    child: Center(
                      child: CachedNetworkImage(
                        imageUrl: room.imageUrl,
                        fit: BoxFit.contain,
                        errorWidget: (context, url, error) {
                          return _imagePlaceholder();
                        },
                      ),
                    ),
                  ),
                ),

                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Pinch or scroll to zoom',
                    style: TextStyle(color: AppColors.sage, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _propertyContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionHeading('PROPERTY OVERVIEW', 'A closer look.'),

        const SizedBox(height: 20),

        _highlights(),

        const SizedBox(height: 30),

        _sectionHeading('THE SPACE', 'About this property.'),

        const SizedBox(height: 16),

        GlassPanel(
          child: Text(
            room.description.trim().isEmpty
                ? 'No property description has been provided.'
                : room.description,
            style: const TextStyle(
              color: AppColors.sage,
              fontSize: 15,
              height: 1.8,
            ),
          ),
        ),

        const SizedBox(height: 30),

        _sectionHeading('COMFORT & CONVENIENCE', 'Amenities.'),

        const SizedBox(height: 16),

        _amenities(),

        const SizedBox(height: 30),

        _sectionHeading('EXPLORE THE NEIGHBORHOOD', 'Location.'),

        const SizedBox(height: 16),

        _locationCard(),

        const SizedBox(height: 20),

        PropertyMessageSection(
          key: ValueKey('message-owner-${room.id}'),
          propertyId: room.id,
          propertyTitle: room.title,
          ownerId: room.ownerId,
          ownerName: room.ownerName,
          city: room.city,
          isPublished: room.isPublished,
          isRestricted: room.isRestricted,
          ownerVerified: room.ownerVerified,
          messagingEnabled: MessagingConfig.enabled,
        ),

        const SizedBox(height: 20),

        if (room.city == 'Oroquieta City' &&
            room.isPublished &&
            !room.isRestricted)
          PropertyDirectionsPanel(
            destination: GeoPoint(
              latitude: room.latitude,
              longitude: room.longitude,
            ),
            propertyName: room.title,
          ),

        const SizedBox(height: 30),

        if (room.city == 'Oroquieta City' &&
            room.isPublished &&
            !room.isRestricted) ...[
          PropertyNeighborhoodSection(
            key: ValueKey('neighborhood-${room.id}'),
            origin: GeoPoint(
              latitude: room.latitude,
              longitude: room.longitude,
            ),
          ),

          const SizedBox(height: 30),
        ],

        _sectionHeading('RESPECTFUL LIVING', 'House rules.'),

        const SizedBox(height: 16),

        _rules(),

        if (room.videoUrl.isNotEmpty) ...[
          const SizedBox(height: 30),

          _sectionHeading('PROPERTY MEDIA', 'Video tour.'),

          const SizedBox(height: 16),

          _videoCard(),
        ],
      ],
    );
  }

  Widget _sectionHeading(String eyebrow, String title) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(eyebrow, style: AppTheme.eyebrow()),

        const SizedBox(height: 10),

        Text(title, style: AppTheme.editorial(fontSize: 30)),
      ],
    );
  }

  Widget _highlights() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 650 ? 4 : 2;

        const spacing = 12.0;

        final width =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;

        final items = [
          (Icons.bed_outlined, room.type, 'Property type'),
          (
            Icons.meeting_room_outlined,
            '${room.slotsAvailable} / ${room.totalSlots}',
            'Available spaces',
          ),
          (Icons.people_outline, room.genderPolicy, 'Occupancy policy'),
          (
            Icons.calendar_month_outlined,
            '${room.minimumStayMonths} month(s)',
            'Minimum stay',
          ),
        ];

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: items.map((item) {
            return SizedBox(
              width: width,
              child: GlassPanel(
                padding: const EdgeInsets.all(18),
                radius: 20,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(item.$1, color: AppColors.gold, size: 28),

                    const SizedBox(height: 18),

                    Text(
                      item.$2,
                      style: const TextStyle(
                        color: AppColors.ivory,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),

                    const SizedBox(height: 7),

                    Text(
                      item.$3,
                      style: const TextStyle(
                        color: AppColors.sage,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  IconData _amenityIcon(String amenity) {
    final value = amenity.toLowerCase();

    if (value.contains('wifi') ||
        value.contains('wi-fi') ||
        value.contains('internet')) {
      return Icons.wifi;
    }

    if (value.contains('aircon') || value.contains('air conditioning')) {
      return Icons.ac_unit;
    }

    if (value.contains('water')) {
      return Icons.water_drop_outlined;
    }

    if (value.contains('kitchen')) {
      return Icons.kitchen_outlined;
    }

    if (value.contains('parking')) {
      return Icons.local_parking;
    }

    if (value.contains('laundry')) {
      return Icons.local_laundry_service_outlined;
    }

    if (value.contains('security') || value.contains('cctv')) {
      return Icons.security_outlined;
    }

    if (value.contains('study')) {
      return Icons.menu_book_outlined;
    }

    if (value.contains('bath')) {
      return Icons.bathtub_outlined;
    }

    if (value.contains('bed') || value.contains('furnished')) {
      return Icons.bed_outlined;
    }

    return Icons.check_circle_outline;
  }

  Widget _amenities() {
    return GlassPanel(
      child: room.amenities.isEmpty
          ? const Text(
              'Amenities have not been specified.',
              style: TextStyle(color: AppColors.sage),
            )
          : Wrap(
              spacing: 12,
              runSpacing: 12,
              children: room.amenities.map((amenity) {
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.elevated,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _amenityIcon(amenity),
                        color: AppColors.gold,
                        size: 21,
                      ),

                      const SizedBox(width: 10),

                      Flexible(
                        child: Text(
                          amenity,
                          style: const TextStyle(
                            color: AppColors.ivory,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
    );
  }

  Widget _locationCard() {
    return GlassPanel(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 150,
            decoration: BoxDecoration(
              gradient: AppColors.emeraldGradient,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.location_on_outlined,
                  color: AppColors.gold,
                  size: 48,
                ),

                const SizedBox(height: 12),

                Text(
                  room.city,
                  textAlign: TextAlign.center,
                  style: AppTheme.editorial(fontSize: 24),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          _informationRow(Icons.location_on_outlined, 'Address', room.location),

          if (room.barangay.isNotEmpty)
            _informationRow(
              Icons.location_city_outlined,
              'Barangay',
              room.barangay,
            ),

          if (room.nearSchool.isNotEmpty)
            _informationRow(
              Icons.school_outlined,
              'Nearby school',
              room.nearSchool,
            ),

          if (room.landmark.isNotEmpty)
            _informationRow(
              Icons.flag_outlined,
              'Nearby landmark',
              room.landmark,
            ),

          if (room.distanceKm > 0)
            _informationRow(
              Icons.route_outlined,
              'Listed distance',
              '${room.distanceKm.toStringAsFixed(1)} km',
            ),

          if (room.walkingMinutes > 0)
            _informationRow(
              Icons.directions_walk,
              'Listed walking time',
              '${room.walkingMinutes} minutes',
            ),
        ],
      ),
    );
  }

  Widget _informationRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.gold, size: 22),

          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(color: AppColors.sage, fontSize: 12),
                ),

                const SizedBox(height: 5),

                Text(
                  value,
                  style: const TextStyle(
                    color: AppColors.ivory,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _rules() {
    return GlassPanel(
      child: room.rules.isEmpty
          ? const Text(
              'No house rules have been provided.',
              style: TextStyle(color: AppColors.sage),
            )
          : Column(
              children: room.rules.map((rule) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.check_circle_outline,
                        color: AppColors.gold,
                        size: 21,
                      ),

                      const SizedBox(width: 12),

                      Expanded(
                        child: Text(
                          rule,
                          style: const TextStyle(
                            color: AppColors.ivory,
                            height: 1.6,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
    );
  }

  Widget _videoCard() {
    return GlassPanel(
      child: Column(
        children: [
          Container(
            height: 170,
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: AppColors.emeraldGradient,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(
              Icons.video_library_outlined,
              color: AppColors.gold,
              size: 60,
            ),
          ),

          const SizedBox(height: 18),

          Text(
            'Explore the space virtually.',
            textAlign: TextAlign.center,
            style: AppTheme.editorial(fontSize: 24),
          ),

          const SizedBox(height: 10),

          const Text(
            'A property video has been provided. '
            'Video playback will be enabled in the media phase.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.sage, height: 1.6, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _rentalCard(BuildContext context) {
    return GlassPanel(
      goldBorder: true,
      padding: const EdgeInsets.all(24),
      radius: 28,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('RENTAL INFORMATION', style: AppTheme.eyebrow()),

          const SizedBox(height: 18),

          Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 8,
            children: [
              Text(
                _price,
                style: AppTheme.editorial(
                  fontSize: 42,
                  color: AppColors.champagne,
                  fontWeight: FontWeight.w700,
                ),
              ),

              const Padding(
                padding: EdgeInsets.only(bottom: 7),
                child: Text('/ month', style: TextStyle(color: AppColors.sage)),
              ),
            ],
          ),

          const SizedBox(height: 20),

          const Divider(),

          _informationRow(
            Icons.meeting_room_outlined,
            'Available spaces',
            '${room.slotsAvailable} of ${room.totalSlots}',
          ),

          _informationRow(
            Icons.calendar_today_outlined,
            'Available from',
            room.availableFrom.isEmpty ? 'Not specified' : room.availableFrom,
          ),

          _informationRow(
            Icons.calendar_month_outlined,
            'Minimum stay',
            '${room.minimumStayMonths} month(s)',
          ),

          _informationRow(
            Icons.bolt_outlined,
            'Utilities',
            room.utilitiesIncluded,
          ),

          const SizedBox(height: 18),

          const Divider(),

          const SizedBox(height: 18),

          PremiumButton(
            label:
                room.isPublished &&
                    !room.isRestricted &&
                    room.slotsAvailable > 0
                ? 'Apply for this property'
                : 'Currently unavailable',

            icon: Icons.calendar_month_outlined,

            onPressed:
                room.isPublished &&
                    !room.isRestricted &&
                    room.slotsAvailable > 0
                ? () => _openBookingApplication(context, room)
                : null,
          ),

          const SizedBox(height: 16),

          const Text(
            'Submit a rental application to the property owner. '
            'A room slot will be reserved once your application '
            'has been approved.',
            style: TextStyle(color: AppColors.sage, fontSize: 13, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _ownerCard() {
    final ownerName = room.ownerName.trim();

    return GlassPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('PROPERTY OWNER', style: AppTheme.eyebrow()),

          const SizedBox(height: 22),

          Row(
            children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: AppColors.elevated,
                child: Text(
                  ownerName.isEmpty ? 'O' : ownerName[0].toUpperCase(),
                  style: AppTheme.editorial(
                    fontSize: 25,
                    color: AppColors.gold,
                  ),
                ),
              ),

              const SizedBox(width: 15),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ownerName.isEmpty ? 'Property owner' : ownerName,
                      style: AppTheme.editorial(fontSize: 22),
                    ),

                    const SizedBox(height: 7),

                    Text(
                      room.ownerVerified
                          ? 'Verified owner'
                          : 'Verification not confirmed',
                      style: TextStyle(
                        color: room.ownerVerified
                            ? AppColors.success
                            : AppColors.sage,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),

              if (room.ownerVerified)
                const Icon(
                  Icons.verified_rounded,
                  color: AppColors.gold,
                  size: 26,
                ),
            ],
          ),

          const SizedBox(height: 20),

          const Divider(),

          const SizedBox(height: 12),

          const Text(
            'Owner verification does not guarantee '
            'property quality or availability.',
            style: TextStyle(color: AppColors.sage, fontSize: 12, height: 1.6),
          ),
        ],
      ),
    );
  }

  Widget _bottomBar(BuildContext context) {
    return Material(
      color: AppColors.surface,
      child: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _price,
                      style: AppTheme.editorial(
                        fontSize: 27,
                        color: AppColors.champagne,
                      ),
                    ),

                    const Text(
                      'per month',
                      style: TextStyle(color: AppColors.sage, fontSize: 11),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: PremiumButton(
                  label: _available ? 'Booking info' : 'Unavailable',
                  onPressed: _available
                      ? () => _bookingInformation(context)
                      : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _bookingInformation(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26),
          ),
          icon: const Icon(
            Icons.calendar_month_outlined,
            color: AppColors.gold,
            size: 44,
          ),
          title: Text(
            'Booking information',
            style: AppTheme.editorial(fontSize: 28),
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _dialogInformationRow(
                  Icons.payments_outlined,
                  'Monthly rent',
                  _price,
                ),
                const SizedBox(height: 12),
                _dialogInformationRow(
                  Icons.meeting_room_outlined,
                  'Available spaces',
                  '${room.slotsAvailable} of ${room.totalSlots}',
                ),
                const SizedBox(height: 12),
                _dialogInformationRow(
                  Icons.calendar_month_outlined,
                  'Minimum stay',
                  '${room.minimumStayMonths} month(s)',
                ),
                const SizedBox(height: 12),
                _dialogInformationRow(
                  Icons.event_available_outlined,
                  'Available from',
                  _formatAvailableFrom(room.availableFrom),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Submitting an application creates a booking request. '
                  'Payment is not required or created at this stage.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.sage,
                    fontSize: 12,
                    height: 1.6,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
              },
              child: const Text('Close'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                _openBookingApplication(context, room);
              },
              child: const Text('Apply'),
            ),
          ],
        );
      },
    );
  }

  Widget _dialogInformationRow(IconData icon, String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppColors.gold, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(color: AppColors.sage, fontSize: 11),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    color: AppColors.ivory,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
