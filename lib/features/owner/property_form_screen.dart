import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseFirestore;

import '../media/models/media_upload_progress.dart';
import '../media/screens/owner_media_screen.dart';
import '../media/models/prepared_media.dart';
import '../media/models/prepared_video.dart';
import '../media/widgets/prepared_media_card.dart';
import '../media/widgets/prepared_video_card.dart';

import '../media/services/local_video_controller.dart';
import '../media/services/media_picker_service.dart';
import '../media/services/media_upload_service.dart';
import '../media/services/owner_video_workflow_service.dart';
import '../../core/media/media_config.dart';

import 'package:image_picker/image_picker.dart' show XFile;
import 'package:video_player/video_player.dart';
import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseException;
import 'package:vrent/features/maps/config/service_area_config.dart';
import 'package:vrent/features/maps/data/oroquieta_barangays.dart';
import 'package:vrent/features/maps/services/property_location_policy.dart';
import 'package:vrent/features/maps/widgets/oroquieta_barangay_field.dart';
import 'package:vrent/features/maps/widgets/service_area_panel.dart';
import 'package:vrent/features/maps/services/location_verification_api.dart';
import 'package:vrent/features/maps/models/location_verification_status.dart'
    as location_model;

import 'package:vrent/features/maps/models/geo_point.dart';
import 'package:vrent/features/maps/widgets/property_location_field.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../core/security/rbac.dart';
import '../../models/app_user.dart';
import '../../models/room.dart';
import '../../repositories/owner_repository.dart';

import '../../shared/widgets/premium_background.dart';
import '../../shared/widgets/premium_button.dart';
import '../../shared/widgets/glass_panel.dart';
import '../../shared/widgets/premium_loading.dart';

enum _SaveIntent { manageMedia, finishListing }

class PropertyFormScreen extends StatefulWidget {
  final AppUser user;
  final Room? room;
  final int? branchNumber;
  final String? mainPropertyId;

  const PropertyFormScreen({
    super.key,
    required this.user,
    this.room,
    this.branchNumber,
    this.mainPropertyId,
  });

  @override
  State<PropertyFormScreen> createState() => _PropertyFormScreenState();
}

class _PropertyFormScreenState extends State<PropertyFormScreen> {
  final _repository = OwnerRepository();
  final _mediaPicker = MediaPickerService();
  final _videoWorkflow = OwnerVideoWorkflowService();
  final _uploader = MediaUploadService();
  final _locationVerificationApi = LocationVerificationApi();

  final List<PreparedMedia> _preparedPhotos = [];
  final List<PreparedVideo> _preparedVideos = [];
  final Map<String, MediaUploadProgress> _uploadProgress = {};
  final Map<String, String> _failedUploadSessions = {};

  bool _pickingMedia = false;
  bool _uploadingMedia = false;
  MediaUploadCancellation? _uploadCancellation;
  VideoWorkflowStage _videoStage = VideoWorkflowStage.selecting;
  double _videoProgress = 0;
  StreamSubscription<dynamic>? _directorySubscription;
  List<String>? _remoteSchools;
  List<String>? _remoteLandmarks;
  String? _savedDraftId;
  Room? _mediaRoom;
  String _saveStatus = '';
  bool _verifyingLocation = false;
  bool _locationVerified = false;
  bool _locationOutsideServiceArea = false;
  bool _locationVerificationUnavailable = false;
  String? _locationVerificationError;

  List<String>? _directoryList(dynamic value, String other) {
    if (value is! List || value.isEmpty || value.length > 250) return null;
    final names = value
        .whereType<String>()
        .map((v) => v.trim())
        .where((v) => v.isNotEmpty && v.length <= 150)
        .toSet();
    if (names.isEmpty) return null;
    return [...names, if (!names.contains(other)) other];
  }

  static const _nearbySchools = <String>[
    // COLLEGES AND UNIVERSITIES
    'University of Science and Technology of Southern Philippines - Oroquieta Campus (USTP)',
    'Misamis University - Oroquieta Campus (MU)',
    'Southern Capital Colleges (SCC)',
    'Dr. Solomon U. Molina College (DSUMC)',

    // PUBLIC NATIONAL HIGH SCHOOLS
    'Misamis Occidental National High School (MONHS)',
    'Misamis Occidental Science and Technology High School (MOSTHS)',
    'Bunga National High School',
    'Rizal National High School',
    'Senote National High School',
    'Talairon National High School',
    'Oroquieta City National High School - Villaflor Campus',

    // PUBLIC INTEGRATED SCHOOLS
    'Apil Integrated School',
    'Clarin Settlement Integrated School',
    'Dullan Integrated School',
    'Langcangan Central Integrated School',
    'Mobod Integrated School',
    'Sebucal Integrated School',
    'Taboc Integrated School',
    'Tipan Integrated School',

    // PRIVATE HIGH SCHOOLS
    'Anchor of Hope Baptist Christian School',
    'Deor & Dune Academe School of Technology',
    'Firm Foundation Christian Academy',
    'Holy Rosary School of Oroquieta City',
    'Stella Maris College',

    // SENIOR HIGH AND TECHNICAL INSTITUTIONS
    'Bless Tribal School Foundation - Oroquieta Campus',
    'C-LAN Institute of Technology',
    'Misamis Occidental Technological Institute',
    'National Institute for Technical Excellence',
    'Southeast Asian Institute - Oroquieta Campus',

    // ADDITIONAL OPTIONS
    'No nearby school',
    'Other school in Oroquieta City',
  ];

  static const _nearbyLandmarks = <String>[
    'Oroquieta City Hall',
    'Oroquieta City Plaza',
    'Oroquieta City Public Market',
    'Other landmark in Oroquieta City',
  ];

  Widget _nearbyChoice({
    required String label,
    required TextEditingController controller,
    required List<String> choices,
    required IconData icon,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          initialValue: choices.contains(controller.text)
              ? controller.text
              : null,
          isExpanded: true,
          decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
          items: choices.map((choice) {
            return DropdownMenuItem<String>(
              value: choice,
              child: Text(choice, overflow: TextOverflow.ellipsis, maxLines: 1),
            );
          }).toList(),
          onChanged: _saving
              ? null
              : (value) {
                  if (value == null) return;

                  setState(() {
                    controller.text = value.startsWith('Other ') ? '' : value;
                  });
                },
        ),
        const SizedBox(height: 12),
        _field(
          controller,
          'Specify $label',
          hint: 'Select above or enter a custom name',
          maxLength: 150,
        ),
      ],
    );
  }

  final _locationPolicy = const PropertyLocationPolicy();

  String? _barangayError;

  final _formKeys = List.generate(5, (_) => GlobalKey<FormState>());

  final _scrollController = ScrollController();

  late final TextEditingController _title;
  late final TextEditingController _location;
  late final TextEditingController _city;
  late final TextEditingController _barangay;
  late final TextEditingController _school;
  late final TextEditingController _landmark;
  late final TextEditingController _price;
  late final TextEditingController _totalSlots;
  late final TextEditingController _availableSlots;
  late final TextEditingController _description;
  late final TextEditingController _customAmenity;
  late final TextEditingController _rules;
  late final TextEditingController _imageUrl;
  late final TextEditingController _videoUrl;
  late final TextEditingController _availableFrom;
  late int _minimumStayMonths;

  late String _type;
  late String _gender;
  late String _utilities;

  final Set<String> _selectedAmenities = {};

  int _step = 0;
  bool _saving = false;
  String _previewUrl = '';

  bool get _editing => widget.room != null;

  bool get _canManage =>
      RBAC.hasPermission(widget.user, Permission.manageProperties);

  static const _types = [
    'Shared Room',
    'Studio',
    'Dormitory Bed',
    'Private Room',
  ];

  static const _genderOptions = ['Mixed', 'Male Only', 'Female Only'];

  static const _minimumStayOptions = [1, 2, 3, 4, 6, 9, 12];

  static const _utilityOptions = [
    'Included',
    'Submetered',
    'Water Included',
    'Electricity Included',
    'Not Included',
  ];

  static const _amenityOptions = [
    'Wi-Fi',
    'Air Conditioning',
    'Electric Fan',
    'Private Bathroom',
    'Shared Bathroom',
    'Kitchen',
    'Refrigerator',
    'Study Area',
    'Laundry Area',
    'Parking',
    'CCTV',
    'Security',
    'Furnished',
    'Bed',
    'Cabinet',
    'Water Supply',
    'Balcony',
    'Common Area',
  ];

  static const _stepTitles = [
    'Property information',
    'Location details',
    'Pricing & availability',
    'Amenities & policies',
    'Property media',
  ];

  static const _stepDescriptions = [
    'Introduce your property to future renters.',
    'Help renters understand the location.',
    'Configure your rental terms and capacity.',
    'Describe the living experience.',
    'Showcase your property and review your listing.',
  ];

  static const _stepIcons = [
    Icons.apartment_outlined,
    Icons.location_on_outlined,
    Icons.payments_outlined,
    Icons.checklist_rounded,
    Icons.image_outlined,
  ];

  @override
  void initState() {
    super.initState();
    _directorySubscription = FirebaseFirestore.instance
        .collection('public_config')
        .doc('oroquieta_directory')
        .snapshots()
        .listen((snapshot) {
          final data = snapshot.data();
          if (!mounted || data == null || data['city'] != 'Oroquieta City') {
            return;
          }
          setState(() {
            _remoteSchools = _directoryList(
              data['schools'],
              'Other school in Oroquieta City',
            );
            _remoteLandmarks = _directoryList(
              data['landmarks'],
              'Other landmark in Oroquieta City',
            );
          });
        }, onError: (Object _) {});

    final room = widget.room;

    _title = TextEditingController(text: room?.title ?? '');

    _location = TextEditingController(text: room?.location ?? '');

    _city = TextEditingController(text: room?.city ?? ServiceAreaConfig.city);

    _barangay = TextEditingController(
      text: OroquietaBarangays.canonicalName(room?.barangay ?? '') ?? '',
    );

    _school = TextEditingController(text: room?.nearSchool ?? '');

    _landmark = TextEditingController(text: room?.landmark ?? '');

    _price = TextEditingController(text: room?.price.toString() ?? '');

    _totalSlots = TextEditingController(
      text: room?.totalSlots.toString() ?? '1',
    );

    _availableSlots = TextEditingController(
      text: room?.slotsAvailable.toString() ?? '1',
    );

    _description = TextEditingController(text: room?.description ?? '');

    _customAmenity = TextEditingController();

    _rules = TextEditingController(text: room?.rules.join('\n') ?? '');

    _imageUrl = TextEditingController(text: room?.imageUrl ?? '');

    _videoUrl = TextEditingController(text: room?.videoUrl ?? '');

    _availableFrom = TextEditingController(text: room?.availableFrom ?? '');

    _minimumStayMonths = room?.minimumStayMonths ?? 1;

    _type = _types.contains(room?.type) ? room!.type : 'Private Room';

    _gender = _genderOptions.contains(room?.genderPolicy)
        ? room!.genderPolicy
        : 'Mixed';

    _utilities = _utilityOptions.contains(room?.utilitiesIncluded)
        ? room!.utilitiesIncluded
        : 'Submetered';

    _selectedAmenities.addAll(room?.amenities ?? []);

    _previewUrl = _imageUrl.text.trim();

    if (!_editing) {
      _totalSlots.addListener(_syncInitialAvailability);
      _syncInitialAvailability();
    }

    if (_editing && room != null && room.latitude != 0 && room.longitude != 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_verifySavedLocation(room.id));
        }
      });
    }
  }

  void _syncInitialAvailability() {
    if (_editing) return;

    final capacity = int.tryParse(_totalSlots.text.trim());

    final value = capacity != null && capacity >= 1 && capacity <= 10000
        ? capacity.toString()
        : '';

    if (_availableSlots.text != value) {
      _availableSlots.text = value;
    }
  }

  @override
  void dispose() {
    _directorySubscription?.cancel();
    _uploadCancellation?.cancel();
    unawaited(_videoWorkflow.cancel());
    _locationVerificationApi.dispose();

    if (!_uploadingMedia) {
      _uploader.dispose();
    }

    _totalSlots.removeListener(_syncInitialAvailability);

    for (final controller in [
      _title,
      _location,
      _city,
      _barangay,
      _school,
      _landmark,
      _price,
      _totalSlots,
      _availableSlots,
      _description,
      _customAmenity,
      _rules,
      _imageUrl,
      _videoUrl,
      _availableFrom,
    ]) {
      controller.dispose();
    }

    _scrollController.dispose();

    super.dispose();
  }

  void _message(String text) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  List<String> _splitRules() {
    return _rules.text
        .split('\n')
        .map((rule) => rule.trim())
        .where((rule) => rule.isNotEmpty)
        .toSet()
        .toList();
  }

  String? _required(String? value, {int maximum = 300}) {
    final text = value?.trim() ?? '';

    if (text.isEmpty) {
      return 'This field is required';
    }

    if (text.length > maximum) {
      return 'Maximum $maximum characters';
    }

    return null;
  }

  String? _integer(String? value, {int minimum = 0, int maximum = 10000}) {
    final number = int.tryParse(value?.trim() ?? '');

    if (number == null || number < minimum || number > maximum) {
      return 'Enter a whole number from '
          '$minimum to $maximum';
    }

    return null;
  }

  String? _validPrice(String? value) {
    final price = double.tryParse(value?.trim() ?? '');

    if (price == null || !price.isFinite || price <= 0 || price > 1000000) {
      return 'Enter a valid monthly rent';
    }

    return null;
  }

  String? _validUrl(String? value) {
    final text = value?.trim() ?? '';

    if (text.isEmpty) return null;

    final uri = Uri.tryParse(text);

    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        text.length > 2000) {
      return 'Enter a valid HTTPS URL';
    }

    return null;
  }

  String? _validDate(String? value) {
    final text = value?.trim() ?? '';

    if (text.isEmpty) return null;

    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(text)) {
      return 'Use YYYY-MM-DD';
    }

    final date = DateTime.tryParse(text);

    if (date == null || DateFormat('yyyy-MM-dd').format(date) != text) {
      return 'Enter a valid calendar date';
    }

    return null;
  }

  bool _validateStep(int step) {
    final valid = _formKeys[step].currentState?.validate() ?? false;

    if (!valid) return false;

    if (step == 1) {
      final barangayError = OroquietaBarangays.isValid(_barangay.text)
          ? null
          : 'Select a valid Oroquieta City barangay.';

      setState(() {
        _barangayError = barangayError;
      });

      final addressError = _locationPolicy.validateAddress(
        city: _city.text,
        barangay: _barangay.text,
        street: _location.text,
      );

      if (addressError != null) {
        _message(addressError);
        return false;
      }
    }

    if (step == 2) {
      final total = int.tryParse(_totalSlots.text.trim());
      final available = int.tryParse(_availableSlots.text.trim());

      if (total == null || available == null || available > total) {
        _message('Available spaces cannot exceed total capacity.');
        return false;
      }
    }

    if (step == 3) {
      if (_selectedAmenities.length > 100) {
        _message('A maximum of 100 amenities is allowed.');
        return false;
      }

      if (_splitRules().length > 100) {
        _message('A maximum of 100 house rules is allowed.');
        return false;
      }

      if (_customAmenity.text.trim().isNotEmpty) {
        _message('Add or clear your custom amenity before continuing.');
        return false;
      }
    }

    return true;
  }

  void _scrollToTop() {
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  void _next() {
    if (_saving || _pickingMedia || _uploadingMedia || !_validateStep(_step)) {
      return;
    }

    if (_step < 4) {
      FocusScope.of(context).unfocus();

      setState(() => _step++);

      _scrollToTop();
    } else {
      _save();
    }
  }

  void _previous() {
    if (_saving || _pickingMedia || _uploadingMedia || _step == 0) return;

    FocusScope.of(context).unfocus();

    setState(() => _step--);

    _scrollToTop();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();

    final firstDate = DateTime(1900);
    final lastDate = DateTime(now.year + 10, 12, 31);

    var initial = DateTime.tryParse(_availableFrom.text.trim()) ?? now;

    if (initial.isBefore(firstDate) || initial.isAfter(lastDate)) {
      initial = now;
    }

    final selected = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: firstDate,
      lastDate: lastDate,
    );

    if (!mounted || selected == null) return;

    setState(() {
      _availableFrom.text = DateFormat('yyyy-MM-dd').format(selected);
    });
  }

  void _addAmenity() {
    final value = _customAmenity.text.trim();

    if (value.isEmpty) return;

    if (value.length > 100) {
      _message('Amenity names must be 100 characters or fewer.');
      return;
    }

    if (_selectedAmenities.length >= 100) {
      _message('A maximum of 100 amenities is allowed.');
      return;
    }

    final exists = _selectedAmenities.any(
      (item) => item.toLowerCase() == value.toLowerCase(),
    );

    if (exists) {
      _customAmenity.clear();
      _message('This amenity is already selected.');
      return;
    }

    setState(() {
      _selectedAmenities.add(value);
      _customAmenity.clear();
    });
  }

  Future<void> _save({_SaveIntent intent = _SaveIntent.manageMedia}) async {
    if (_pickingMedia || _uploadingMedia || _saving) return;

    if (!_canManage) {
      _message('Verified owner account required.');
      return;
    }

    // Every form stays mounted in the IndexedStack.
    // Validate all five stages before writing to Firestore.
    for (var index = 0; index < 5; index++) {
      if (!_validateStep(index)) {
        setState(() => _step = index);
        _scrollToTop();
        return;
      }
    }

    if (widget.room?.isPublished == true) {
      final publicationError = _locationPolicy.validatePublication(
        city: _city.text,
        barangay: _barangay.text,
        street: _location.text,
        point: _propertyLocation,
      );

      if (publicationError != null) {
        _message(publicationError);

        setState(() => _step = 1);

        _scrollToTop();

        return;
      }
    }

    final total = int.parse(_totalSlots.text.trim());

    final available = int.parse(_availableSlots.text.trim());

    setState(() => _saving = true);

    try {
      final previous = widget.room;

      final room = Room(
        id: previous?.id ?? _savedDraftId ?? '',
        title: _title.text.trim(),
        type: _type,
        location: _location.text.trim(),
        city: _locationPolicy.normalizeCity(_city.text),
        barangay: _locationPolicy.normalizeBarangay(_barangay.text),
        nearSchool: _school.text.trim(),
        landmark: _landmark.text.trim(),
        distanceKm: previous?.distanceKm ?? 0,
        walkingMinutes: previous?.walkingMinutes ?? 0,
        genderPolicy: _gender,
        utilitiesIncluded: _utilities,
        price: double.parse(_price.text.trim()),
        amenities: _selectedAmenities.toList(),
        tags: previous?.tags ?? [],
        slotsAvailable: available,
        totalSlots: total,
        availableFrom: _availableFrom.text.trim(),
        minimumStayMonths: _minimumStayMonths,
        ownerId: widget.user.uid,
        ownerName: widget.user.fullName,
        ownerVerified: widget.user.isVerified,
        description: _description.text.trim(),
        rules: _splitRules(),
        imageUrl: _imageUrl.text.trim(),
        videoUrl: _videoUrl.text.trim(),
        latitude: _propertyLocation?.latitude ?? 0,
        longitude: _propertyLocation?.longitude ?? 0,
        isPublished: previous?.isPublished ?? false,
        isBranch:
            previous?.isBranch ??
            (widget.branchNumber != null && widget.branchNumber! > 1),
        branchNumber: previous?.branchNumber ?? widget.branchNumber ?? 1,
        mainPropertyId: previous?.mainPropertyId ?? widget.mainPropertyId ?? '',
      );

      final propertyId = await _repository.saveProperty(
        room: room,
        editing: _editing || _savedDraftId != null,
      );
      _savedDraftId = propertyId;
      if (!mounted) return;

      if (_propertyLocation?.hasLocation == true) {
        await _verifySavedLocation(propertyId);
      }

      final mediaComplete = await _uploadPendingMedia();

      if (!mounted || !mediaComplete) return;

      if (intent == _SaveIntent.finishListing) {
        Navigator.of(context).pop(true);
        return;
      }

      // Stay on the listing route. The secure media manager requires a
      // persisted property ID; do not create another property to add media.
      setState(() {
        _mediaRoom = previous?.isRestricted == true ? previous! : room;
      });
    } on FirebaseException catch (error) {
      if (error.code == 'permission-denied') {
        _message(
          'Property saving denied. Check owner verification '
          'and Firebase security permissions.',
        );
      } else if (error.code == 'unavailable') {
        _message('Firebase is unavailable. Check your internet connection.');
      } else {
        _message(
          'Unable to save property (${error.code}): ${error.message ?? error.toString()}',
        );
      }
    } on StateError catch (error) {
      _message(error.message.toString());
    } catch (error, stackTrace) {
      debugPrint('Property save failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      _message('Unexpected error while saving property: $error');
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
          _saveStatus = '';
        });
      }
    }
  }

  // ========================================
  // SAVE-FIRST MEDIA UPLOAD
  // ========================================

  bool _isPending(PreparedMedia media) {
    final progress = _uploadProgress[media.id];

    return progress == null || !progress.isCompleted;
  }

  Future<void> _cleanupFailedSession(String mediaId) async {
    final sessionId = _failedUploadSessions.remove(mediaId);

    if (sessionId == null || sessionId.isEmpty) return;

    await _uploader.cancelReservedSession(sessionId);
  }

  Future<bool> _uploadPendingMedia() async {
    final propertyId = _savedDraftId;

    if (propertyId == null) {
      _message('Save the property draft before uploading media.');
      return false;
    }

    if (_uploadingMedia) return false;

    final photos = _preparedPhotos.where(_isPending).toList();
    final videos = _preparedVideos
        .where((video) => _isPending(video.toPreparedMedia()))
        .map((video) => video.toPreparedMedia())
        .toList();

    final pending = [...photos, ...videos];

    if (!MediaConfig.isConfigured) {
      if (pending.isEmpty) {
        _message('Draft saved successfully.');
        return true;
      }

      _message(
        'Draft saved. Prepared media is retained; online storage is not configured.',
      );
      return false;
    }

    if (pending.isEmpty) return true;

    final cancellation = MediaUploadCancellation();

    if (mounted) {
      setState(() {
        _uploadingMedia = true;
        _uploadCancellation = cancellation;
      });
    }

    var failed = false;

    try {
      for (var offset = 0; offset < pending.length; offset += 5) {
        final batch = pending.skip(offset).take(5).toList();

        for (final media in batch) {
          await _cleanupFailedSession(media.id);
        }
        if (!mounted) return false;

        final result = await _uploader.uploadBatch(
          propertyId: propertyId,
          items: batch,
          cancellation: cancellation,
          onProgress: (batchResult) {
            if (!mounted) return;

            setState(() {
              for (final progress in batchResult.items) {
                _uploadProgress[progress.media.id] = progress;

                if (progress.isCompleted) {
                  _preparedPhotos.removeWhere(
                    (item) => item.id == progress.media.id,
                  );
                  _preparedVideos.removeWhere(
                    (item) => item.id == progress.media.id,
                  );
                  _failedUploadSessions.remove(progress.media.id);
                }
              }

              final active = batchResult.items.lastOrNull;

              if (active != null) {
                _saveStatus = active.stage.label;
              }
            });
          },
        );

        for (final progress in result.items) {
          if (progress.isCompleted) continue;

          failed = true;

          if (progress.hasSession) {
            _failedUploadSessions[progress.media.id] = progress.sessionId!;
          }
        }

        if (failed || cancellation.isCancelled) break;
      }
    } catch (_) {
      failed = true;
    } finally {
      if (mounted) {
        setState(() {
          _uploadingMedia = false;
          _uploadCancellation = null;
          _saveStatus = '';
        });
      }
    }

    if (!mounted) return false;

    // Cancellation between batches must not discard unsent selections.
    if (_preparedPhotos.isNotEmpty || _preparedVideos.isNotEmpty) {
      failed = true;
    }

    if (failed) {
      _message(
        'Draft saved. Some media was not uploaded. '
        'Your selections are retained; use Retry to continue.',
      );
      return false;
    }

    return true;
  }

  Future<void> _retryMediaItem(PreparedMedia media) async {
    if (_uploadingMedia || _saving || _pickingMedia) return;

    final propertyId = _savedDraftId;

    if (propertyId == null) {
      _message('Save the property draft before uploading media.');
      return;
    }

    if (!MediaConfig.isConfigured) {
      _message('Online storage is not configured. The selection is retained.');
      return;
    }

    final cancellation = MediaUploadCancellation();

    setState(() {
      _uploadingMedia = true;
      _uploadCancellation = cancellation;
      _saveStatus = 'Retrying upload';
    });

    try {
      await _cleanupFailedSession(media.id);
      if (!mounted) return;
      final result = await _uploader.uploadMedia(
        propertyId: propertyId,
        media: media,
        cancellation: cancellation,
        onProgress: (progress) {
          if (!mounted) return;

          setState(() {
            _uploadProgress[media.id] = progress;
            _saveStatus = progress.stage.label;
          });
        },
      );

      if (!mounted) return;

      if (result.isCompleted) {
        setState(() {
          _preparedPhotos.removeWhere((item) => item.id == media.id);
          _preparedVideos.removeWhere((item) => item.id == media.id);
          _failedUploadSessions.remove(media.id);
          _saveStatus = '';
        });
        _message('Media uploaded successfully.');
        return;
      }

      if (result.hasSession) {
        _failedUploadSessions[media.id] = result.sessionId!;
      }

      _message(result.errorMessage ?? 'Upload failed. Please retry again.');
    } catch (_) {
      _message('Upload failed. Please retry again.');
    } finally {
      if (mounted) {
        setState(() {
          _uploadingMedia = false;
          _uploadCancellation = null;
          _saveStatus = '';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final savedRoom = _mediaRoom;
    final savedId = _savedDraftId;
    if (savedRoom != null && savedId != null) {
      return OwnerMediaScreen(
        key: ValueKey('listing-media-$savedId'),
        user: widget.user,
        room: savedRoom,
        savedPropertyId: savedId,
        onFinishListing: () => Navigator.of(context).pop(true),
      );
    }

    final busy = _saving || _pickingMedia || _uploadingMedia;
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !busy,
          title: Text(
            _editing
                ? 'Edit property'
                : widget.branchNumber != null && widget.branchNumber! > 1
                ? 'Create branch property #${widget.branchNumber}'
                : 'Create listing',
          ),
        ),

        body: PremiumBackground(
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(20),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 850),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _header(),

                            const SizedBox(height: 26),

                            _progress(),

                            const SizedBox(height: 26),

                            IndexedStack(
                              index: _step,
                              children: [
                                _stage(0, _propertyInformation()),
                                _stage(1, _locationInformation()),
                                _stage(2, _pricingInformation()),
                                _stage(3, _amenitiesInformation()),
                                _stage(4, _mediaInformation()),
                              ],
                            ),

                            const SizedBox(height: 30),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                _bottomActions(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _editing ? 'REFINE YOUR LISTING' : 'CREATE YOUR LISTING',
          style: AppTheme.eyebrow(),
        ),

        const SizedBox(height: 12),

        Text(
          _editing ? 'Make it even better.' : 'A space worth sharing.',
          style: AppTheme.editorial(fontSize: 38),
        ),

        const SizedBox(height: 12),

        Text(
          _editing
              ? 'Update your existing property information.'
              : 'Create a property listing in five simple stages.',
          style: const TextStyle(color: AppColors.sage, height: 1.6),
        ),
      ],
    );
  }

  Widget _progress() {
    return GlassPanel(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'STEP ${_step + 1} OF 5',
                  style: AppTheme.eyebrow(),
                ),
              ),

              Text(
                '${((_step + 1) / 5 * 100).round()}%',
                style: const TextStyle(
                  color: AppColors.champagne,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          Row(
            children: List.generate(5, (index) {
              final active = index == _step;
              final completed = index < _step;

              return Expanded(
                child: Column(
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: active || completed
                            ? AppColors.gold
                            : AppColors.elevated,
                      ),
                      child: Center(
                        child: completed
                            ? const Icon(
                                Icons.check_rounded,
                                color: AppColors.background,
                                size: 20,
                              )
                            : Text(
                                '${index + 1}',
                                style: TextStyle(
                                  color: active
                                      ? AppColors.background
                                      : AppColors.sage,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                      ),
                    ),

                    const SizedBox(height: 8),

                    Icon(
                      _stepIcons[index],
                      color: active ? AppColors.gold : AppColors.sage,
                      size: 20,
                    ),
                  ],
                ),
              );
            }),
          ),

          const SizedBox(height: 20),

          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: (_step + 1) / 5,
              minHeight: 6,
              color: AppColors.gold,
              backgroundColor: AppColors.elevated,
            ),
          ),
        ],
      ),
    );
  }

  Widget _stage(int index, List<Widget> children) {
    return Form(
      key: _formKeys[index],
      child: GlassPanel(
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(_stepIcons[index], color: AppColors.gold, size: 38),

            const SizedBox(height: 16),

            Text(_stepTitles[index], style: AppTheme.editorial(fontSize: 29)),

            const SizedBox(height: 10),

            Text(
              _stepDescriptions[index],
              style: const TextStyle(color: AppColors.sage, height: 1.6),
            ),

            const SizedBox(height: 26),

            ...children,
          ],
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    String? hint,
    IconData? icon,
    String? Function(String?)? validator,
    TextInputType? keyboardType,
    int lines = 1,
    int? maxLength,
    bool readOnly = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: TextFormField(
        controller: controller,
        enabled: !_saving,
        readOnly: readOnly,
        validator: validator,
        keyboardType: keyboardType,
        maxLines: lines,
        maxLength: maxLength,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          prefixIcon: icon == null ? null : Icon(icon),
          alignLabelWithHint: lines > 1,
        ),
      ),
    );
  }

  Widget _dropdown(
    String label,
    String value,
    List<String> options,
    ValueChanged<String> onChanged,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: DropdownButtonFormField<String>(
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: options.map((option) {
          return DropdownMenuItem(value: option, child: Text(option));
        }).toList(),
        onChanged: _saving
            ? null
            : (value) {
                if (value != null) {
                  onChanged(value);
                }
              },
      ),
    );
  }

  Widget _minimumStayDropdown() {
    final options = {..._minimumStayOptions, _minimumStayMonths}.toList()
      ..sort();

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: DropdownButtonFormField<int>(
        initialValue: _minimumStayMonths,
        isExpanded: true,
        decoration: const InputDecoration(
          labelText: 'Minimum stay',
          prefixIcon: Icon(Icons.calendar_month_outlined),
        ),
        items: options.map((months) {
          return DropdownMenuItem<int>(
            value: months,
            child: Text(months == 1 ? '1 month' : '$months months'),
          );
        }).toList(),
        onChanged: _saving
            ? null
            : (value) {
                if (value != null) {
                  setState(() => _minimumStayMonths = value);
                }
              },
      ),
    );
  }

  List<Widget> _propertyInformation() {
    return [
      _field(
        _title,
        'Property name',
        hint: 'e.g. Emerald Residence',
        icon: Icons.apartment_outlined,
        validator: (value) => _required(value, maximum: 150),
        maxLength: 150,
      ),

      _dropdown('Property type', _type, _types, (value) {
        setState(() => _type = value);
      }),

      _field(
        _description,
        'Property description',
        hint: 'Describe the property and living experience.',
        lines: 6,
        maxLength: 10000,
        validator: (value) => _required(value, maximum: 10000),
      ),
    ];
  }

  GeoPoint? _selectedPropertyLocation;

  bool _propertyLocationChanged = false;

  GeoPoint? get _propertyLocation {
    if (_propertyLocationChanged) {
      return _selectedPropertyLocation;
    }

    final room = widget.room;

    if (room == null) return null;

    final point = GeoPoint(latitude: room.latitude, longitude: room.longitude);

    return point.hasLocation ? point : null;
  }

  void _updatePropertyLocation(GeoPoint? point) {
    if (_saving) return;

    if (point != null && !point.hasLocation) {
      _message('Invalid property coordinates.');
      return;
    }

    final propertyId = _savedDraftId ?? widget.room?.id;

    setState(() {
      _propertyLocationChanged = true;
      _selectedPropertyLocation = point;
      _locationVerified = false;
      _locationOutsideServiceArea = false;
      _locationVerificationUnavailable = false;
      _locationVerificationError = null;
      _verifyingLocation = false;
    });

    if (point == null) return;

    if (propertyId != null) {
      unawaited(_verifySavedLocation(propertyId));
    }
  }

  Future<void> _verifySavedLocation(String propertyId) async {
    if (!mounted || _verifyingLocation) return;

    setState(() {
      _verifyingLocation = true;
      _locationVerified = false;
      _locationOutsideServiceArea = false;
      _locationVerificationUnavailable = false;
      _locationVerificationError = null;
    });

    try {
      final result = await _locationVerificationApi.verify(propertyId);

      if (!mounted) return;

      setState(() {
        _locationVerified = result.isVerified;
        _locationOutsideServiceArea =
            result.status == location_model.LocationVerificationStatus.unknown;
        _locationVerificationUnavailable =
            !result.verificationEnabled ||
            result.status ==
                location_model.LocationVerificationStatus.unavailable;
      });
    } on LocationVerificationException catch (error) {
      if (!mounted) return;

      setState(() {
        _locationVerified = false;
        _locationOutsideServiceArea = error.code == 'outside_service_area';
        _locationVerificationUnavailable = error.code != 'outside_service_area';
        _locationVerificationError = error.message;
      });

      debugPrint(
        'Property location verification failed '
        '(code=${error.code}, status=${error.statusCode})',
      );
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _locationVerified = false;
        _locationOutsideServiceArea = false;
        _locationVerificationUnavailable = true;
        _locationVerificationError =
            'Verification temporarily unavailable. Please retry.';
      });
      debugPrint('Property location verification failed: $error');
    } finally {
      if (mounted) {
        setState(() => _verifyingLocation = false);
      }
    }
  }

  Widget _buildLocationVerificationStatus() {
    final point = _propertyLocation;

    IconData icon;
    Color color;
    String title;
    String message;
    bool showRetry = false;

    if (point == null || !point.hasLocation) {
      icon = Icons.location_off_outlined;
      color = AppColors.sage;
      title = 'Location not selected';
      message = 'Pin the property on the map to verify it.';
    } else if (_verifyingLocation) {
      icon = Icons.autorenew_rounded;
      color = AppColors.gold;
      title = 'Verifying location';
      message = 'Checking the pin within Oroquieta City.';
    } else if (_locationOutsideServiceArea) {
      icon = Icons.location_off_outlined;
      color = const Color(0xFFE57373);
      title = 'Outside service area';
      message = 'VRent only supports properties within Oroquieta City.';
      showRetry = true;
    } else if (_locationVerified) {
      icon = Icons.verified_outlined;
      color = AppColors.success;
      title = 'Location verified';
      message = 'The property is within Oroquieta City.';
    } else if (_locationVerificationUnavailable) {
      icon = Icons.cloud_off_outlined;
      color = AppColors.gold;
      title = 'Verification temporarily unavailable';
      message = _locationVerificationError ?? 'The verification service is unavailable. Draft saving remains available.';
      showRetry = true;
    } else {
      icon = Icons.pending_outlined;
      color = AppColors.gold;
      title = 'Location verification pending';
      message = _savedDraftId != null || _editing
          ? 'Retry verification for the exact selected coordinates.'
          : 'Save the property draft to verify this map pin automatically.';
      showRetry = _savedDraftId != null || _editing;
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      message,
                      style: const TextStyle(
                        color: AppColors.sage,
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (showRetry) ...[
            const SizedBox(height: 12),
            PremiumButton(
              label: 'Retry verification',
              outlined: true,
              icon: Icons.refresh_rounded,
              onPressed: _saving
                  ? null
                  : () {
                      final propertyId = _savedDraftId ?? widget.room?.id;
                      if (propertyId != null) {
                        unawaited(_verifySavedLocation(propertyId));
                      }
                    },
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _locationInformation() {
    final unsupportedExistingCity = !ServiceAreaConfig.isSupportedCity(
      _city.text,
    );

    return [
      const ServiceAreaPanel(),

      const SizedBox(height: 22),

      if (unsupportedExistingCity) ...[
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.elevated,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE57373)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Unsupported existing city',
                style: TextStyle(
                  color: Color(0xFFE57373),
                  fontWeight: FontWeight.w700,
                ),
              ),

              const SizedBox(height: 8),

              Text(
                'Current city: ${_city.text}',
                style: const TextStyle(color: AppColors.sage),
              ),

              const SizedBox(height: 8),

              const Text(
                'Only correct this address if the property '
                'is physically located within Oroquieta City.',
                style: TextStyle(color: AppColors.sage, height: 1.5),
              ),

              const SizedBox(height: 12),

              PremiumButton(
                label: 'Correct property city',
                outlined: true,
                onPressed: _saving || !_canManage
                    ? null
                    : () {
                        setState(() {
                          _city.text = ServiceAreaConfig.city;
                          _barangay.clear();
                          _location.clear();
                          _propertyLocationChanged = true;
                          _selectedPropertyLocation = null;
                        });
                      },
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),
      ],

      OroquietaBarangayField(
        value: _barangay.text,
        enabled: !_saving && _canManage && !unsupportedExistingCity,
        errorText: _barangayError,
        onChanged: (value) {
          if (_saving || !_canManage) return;

          setState(() {
            _barangay.text = value;
            _barangayError = null;
          });
        },
      ),

      const SizedBox(height: 20),

      _field(
        _location,
        'Complete property address',
        hint: 'Street, house number, or purok',
        icon: Icons.home_outlined,
        lines: 2,
        maxLength: 250,
        validator: (value) => _required(value, maximum: 250),
      ),

      _nearbyChoice(
        label: 'Nearby school',
        controller: _school,
        choices: _remoteSchools ?? _nearbySchools,
        icon: Icons.school_outlined,
      ),

      _nearbyChoice(
        label: 'Nearby landmark',
        controller: _landmark,
        choices: _remoteLandmarks ?? _nearbyLandmarks,
        icon: Icons.flag_outlined,
      ),

      PropertyLocationField(
        value: _propertyLocation,
        enabled: !_saving && _canManage && !unsupportedExistingCity,
        requiredLocation: false,
        onChanged: _updatePropertyLocation,
      ),

      const SizedBox(height: 16),

      _buildLocationVerificationStatus(),

      const SizedBox(height: 14),

      const Text(
        'You may save an unverified property as a draft. '
        'Publication requires a verified location '
        'within Oroquieta City.',
        style: TextStyle(color: AppColors.sage, fontSize: 12, height: 1.6),
      ),
    ];
  }

  List<Widget> _pricingInformation() {
    return [
      _field(
        _price,
        'Monthly rent (PHP)',
        hint: '3500',
        icon: Icons.payments_outlined,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        validator: _validPrice,
      ),

      _field(
        _totalSlots,
        'Total capacity',
        icon: Icons.groups_outlined,
        keyboardType: TextInputType.number,
        validator: (value) => _integer(value, minimum: 1),
        readOnly: _editing,
      ),

      _field(
        _availableSlots,
        'Available spaces',
        icon: Icons.meeting_room_outlined,
        keyboardType: TextInputType.number,
        readOnly: true,
        validator: (value) {
          final error = _integer(value);

          if (error != null) return error;

          final total = int.tryParse(_totalSlots.text.trim());

          final available = int.tryParse(value?.trim() ?? '');

          if (total != null && available != null && available > total) {
            return 'Cannot exceed total capacity';
          }

          return null;
        },
      ),

      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.elevated,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.lock_outline, color: AppColors.gold, size: 22),

            const SizedBox(width: 12),

            Expanded(
              child: Text(
                _editing
                    ? 'Capacity and availability are protected '
                          'by the booking system.'
                    : 'New properties start with all spaces '
                          'available. Approved bookings will '
                          'automatically update availability.',
                style: const TextStyle(
                  color: AppColors.sage,
                  fontSize: 12,
                  height: 1.6,
                ),
              ),
            ),
          ],
        ),
      ),

      const SizedBox(height: 20),

      _minimumStayDropdown(),

      TextFormField(
        controller: _availableFrom,
        enabled: !_saving,
        validator: _validDate,
        decoration: InputDecoration(
          labelText: 'Available from (optional)',
          hintText: 'YYYY-MM-DD',
          prefixIcon: const Icon(Icons.calendar_today_outlined),
          suffixIcon: IconButton(
            tooltip: 'Select date',
            onPressed: _saving ? null : _pickDate,
            icon: const Icon(Icons.date_range_rounded),
          ),
        ),
      ),
    ];
  }

  List<Widget> _amenitiesInformation() {
    final amenities = {..._amenityOptions, ..._selectedAmenities}.toList();

    return [
      _dropdown('Gender policy', _gender, _genderOptions, (value) {
        setState(() => _gender = value);
      }),

      _dropdown('Utilities', _utilities, _utilityOptions, (value) {
        setState(() => _utilities = value);
      }),

      Text('Property amenities', style: AppTheme.editorial(fontSize: 24)),

      const SizedBox(height: 8),

      Text(
        '${_selectedAmenities.length} selected',
        style: const TextStyle(color: AppColors.sage, fontSize: 12),
      ),

      const SizedBox(height: 18),

      Wrap(
        spacing: 10,
        runSpacing: 10,
        children: amenities.map((amenity) {
          final selected = _selectedAmenities.contains(amenity);

          return FilterChip(
            label: Text(amenity),
            selected: selected,
            selectedColor: AppColors.gold,
            checkmarkColor: AppColors.background,
            labelStyle: TextStyle(
              color: selected ? AppColors.background : AppColors.ivory,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
            onSelected: _saving
                ? null
                : (value) {
                    if (value && _selectedAmenities.length >= 100) {
                      _message('Amenity limit reached.');
                      return;
                    }

                    setState(() {
                      if (value) {
                        _selectedAmenities.add(amenity);
                      } else {
                        _selectedAmenities.remove(amenity);
                      }
                    });
                  },
          );
        }).toList(),
      ),

      const SizedBox(height: 24),

      Row(
        children: [
          Expanded(
            child: TextField(
              controller: _customAmenity,
              enabled: !_saving,
              decoration: const InputDecoration(labelText: 'Custom amenity'),
              onSubmitted: (_) => _addAmenity(),
            ),
          ),

          const SizedBox(width: 10),

          Material(
            color: AppColors.gold,
            borderRadius: BorderRadius.circular(16),
            child: IconButton(
              tooltip: 'Add custom amenity',
              onPressed: _saving ? null : _addAmenity,
              icon: const Icon(Icons.add_rounded, color: AppColors.background),
            ),
          ),
        ],
      ),

      const SizedBox(height: 28),

      Text('House rules', style: AppTheme.editorial(fontSize: 24)),

      const SizedBox(height: 14),

      _field(
        _rules,
        'Enter one rule per line',
        hint: 'No smoking\nRespect quiet hours\nKeep shared areas clean',
        lines: 5,
        validator: (_) {
          if (_splitRules().length > 100) {
            return 'Maximum 100 house rules';
          }

          return null;
        },
      ),
    ];
  }

  Future<void> _pickGalleryPhotos() async {
    if (_saving || _pickingMedia || _uploadingMedia || !_canManage) {
      return;
    }

    final remaining = MediaConfig.maximumImages - _preparedPhotos.length;

    if (remaining <= 0) {
      _message(
        'The maximum of ${MediaConfig.maximumImages} photos is selected.',
      );
      return;
    }

    setState(() => _pickingMedia = true);

    try {
      final result = await _mediaPicker.pickPhotographs(
        maximumItems: remaining,
      );

      if (!mounted) return;

      final existing = _preparedPhotos.map((item) => item.checksum).toSet();

      final additions = result.items
          .where((item) => existing.add(item.checksum))
          .take(remaining)
          .toList();

      setState(() => _preparedPhotos.addAll(additions));

      if (result.hasFailures) {
        _message(result.failures.first.message);
      } else if (additions.isNotEmpty) {
        _message('${additions.length} photo(s) prepared for upload.');
      }
    } catch (error) {
      _message(error.toString());
    } finally {
      if (mounted) {
        setState(() => _pickingMedia = false);
      }
    }
  }

  Future<void> _pickGalleryVideo() async {
    if (_saving || _pickingMedia || _uploadingMedia || !_canManage) {
      return;
    }

    if (_preparedVideos.length >= MediaConfig.maximumVideos) {
      _message(
        'The maximum of ${MediaConfig.maximumVideos} videos is selected.',
      );
      return;
    }

    setState(() {
      _pickingMedia = true;
      _videoStage = VideoWorkflowStage.selecting;
      _videoProgress = 0;
    });

    try {
      final video = await _videoWorkflow.selectFromGallery(
        onProgress: (stage, progress) {
          if (!mounted) return;

          setState(() {
            _videoStage = stage;
            _videoProgress = progress.clamp(0.0, 1.0);
          });
        },
      );

      if (!mounted || video == null) return;

      if (_preparedVideos.any((item) => item.checksum == video.checksum)) {
        _message('This video has already been prepared.');
        return;
      }

      setState(() => _preparedVideos.add(video));

      _message('Video compressed and prepared for upload.');
    } catch (error) {
      _message(error.toString());
    } finally {
      if (mounted) {
        setState(() {
          _pickingMedia = false;
          _videoProgress = 0;
        });
      }
    }
  }

  Future<void> _cancelVideoPreparation() async {
    await _videoWorkflow.cancel();

    if (mounted) {
      setState(() {
        _pickingMedia = false;
        _videoProgress = 0;
      });
    }
  }

  Future<void> _previewPreparedVideo(PreparedVideo video) async {
    final path = video.localPath;

    if (path == null || path.isEmpty) {
      _message('This video preview is no longer available on this device.');
      return;
    }

    final controller = createLocalVideoController(
      XFile(path, name: video.fileName, mimeType: video.contentType),
    );

    try {
      await controller.initialize();
    } catch (_) {
      controller.dispose();
      _message('Unable to preview this video.');
      return;
    }

    if (!mounted) {
      controller.dispose();
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: AppColors.elevated,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AspectRatio(
                  aspectRatio: controller.value.aspectRatio == 0
                      ? 16 / 9
                      : controller.value.aspectRatio,
                  child: VideoPlayer(controller),
                ),
                const SizedBox(height: 12),
                VideoProgressIndicator(controller, allowScrubbing: true),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    child: const Text('Close'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    controller.dispose();
  }

  Future<void> _editMediaCaption(PreparedMedia media) async {
    final controller = TextEditingController(text: media.caption);

    final updated = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Media caption'),
          content: TextField(
            controller: controller,
            maxLines: 3,
            maxLength: 500,
            decoration: const InputDecoration(hintText: 'Optional caption'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () =>
                  Navigator.of(dialogContext).pop(controller.text.trim()),
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    controller.dispose();

    if (updated == null || !mounted) return;

    setState(() {
      final index = _preparedPhotos.indexWhere((item) => item.id == media.id);

      if (index >= 0) {
        _preparedPhotos[index] = media.copyWith(caption: updated);
      }

      final videoIndex = _preparedVideos.indexWhere(
        (item) => item.id == media.id,
      );

      if (videoIndex >= 0) {
        _preparedVideos[videoIndex] = _preparedVideos[videoIndex].copyWith(
          caption: updated,
        );
      }
    });
  }

  List<Widget> _mediaInformation() {
    return [
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.elevated,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.gold),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Manage property media',
              style: AppTheme.editorial(fontSize: 23),
            ),
            const SizedBox(height: 8),
            const Text(
              'Save your listing details first to unlock the full media '
              'manager here: gallery, camera, cover photo, video tours, '
              '360° panoramas and cloud storage information.',
              style: TextStyle(color: AppColors.sage, height: 1.5),
            ),
            const SizedBox(height: 14),
            PremiumButton(
              label: 'Save & open media manager',
              icon: Icons.perm_media_outlined,
              onPressed:
                  _saving || _uploadingMedia || _pickingMedia || !_canManage
                  ? null
                  : _save,
            ),
          ],
        ),
      ),
      const SizedBox(height: 26),
      Text('Property photographs', style: AppTheme.editorial(fontSize: 24)),
      const SizedBox(height: 8),
      const Text(
        'Select up to 15 photos. Images are compressed on your device '
        'before upload.',
        style: TextStyle(color: AppColors.sage, fontSize: 12, height: 1.5),
      ),
      const SizedBox(height: 14),

      if (_preparedPhotos.isEmpty)
        _imagePreview()
      else
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final media in _preparedPhotos)
              SizedBox(
                width: 260,
                child: PreparedMediaCard(
                  media: media,
                  onRemove: _saving || _uploadingMedia || _pickingMedia
                      ? null
                      : () => setState(() => _preparedPhotos.remove(media)),
                  onEditCaption: _saving || _uploadingMedia || _pickingMedia
                      ? null
                      : () => _editMediaCaption(media),
                ),
              ),
          ],
        ),

      const SizedBox(height: 16),

      PremiumButton(
        label: _preparedPhotos.isEmpty
            ? 'Choose photos from gallery'
            : 'Add more photos',
        icon: Icons.photo_library_outlined,
        onPressed:
            _saving ||
                _pickingMedia ||
                _uploadingMedia ||
                !_canManage ||
                _preparedPhotos.length >= MediaConfig.maximumImages
            ? null
            : _pickGalleryPhotos,
      ),

      const SizedBox(height: 28),

      Text('Virtual tour video', style: AppTheme.editorial(fontSize: 24)),
      const SizedBox(height: 8),
      const Text(
        'MP4 only · Maximum 50 MB after compression · Maximum 5 minutes',
        style: TextStyle(color: AppColors.sage, fontSize: 12, height: 1.5),
      ),
      const SizedBox(height: 14),

      if (_preparedVideos.isEmpty)
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.elevated,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border),
          ),
          child: const Column(
            children: [
              Icon(
                Icons.video_library_outlined,
                size: 48,
                color: AppColors.gold,
              ),
              SizedBox(height: 12),
              Text('Select a property walkthrough video'),
            ],
          ),
        )
      else
        Column(
          children: [
            for (final video in _preparedVideos)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: PreparedVideoCard(
                  video: video,
                  onRemove: _saving || _uploadingMedia || _pickingMedia
                      ? null
                      : () => setState(() => _preparedVideos.remove(video)),
                  onEditCaption: _saving || _uploadingMedia || _pickingMedia
                      ? null
                      : () => _editMediaCaption(video.toPreparedMedia()),
                  onPreview: () => _previewPreparedVideo(video),
                ),
              ),
          ],
        ),

      const SizedBox(height: 16),

      PremiumButton(
        label: _preparedVideos.isEmpty
            ? 'Choose video from gallery'
            : 'Add another video',
        icon: Icons.video_library_outlined,
        outlined: true,
        onPressed:
            _saving ||
                _pickingMedia ||
                _uploadingMedia ||
                !_canManage ||
                _preparedVideos.length >= MediaConfig.maximumVideos
            ? null
            : _pickGalleryVideo,
      ),

      if (_pickingMedia) ...[
        const SizedBox(height: 16),
        LinearProgressIndicator(value: _videoProgress),
        const SizedBox(height: 8),
        Text(
          '${_videoStage.label}...',
          style: const TextStyle(color: AppColors.sage, fontSize: 12),
        ),
        if (_videoWorkflow.isBusy)
          TextButton.icon(
            onPressed: _cancelVideoPreparation,
            icon: const Icon(Icons.close),
            label: const Text('Cancel compression'),
          ),
      ],

      if (_uploadingMedia) ...[
        const SizedBox(height: 16),
        const LinearProgressIndicator(),
        const SizedBox(height: 8),
        Text(
          _saveStatus.isEmpty ? 'Uploading media...' : _saveStatus,
          style: const TextStyle(color: AppColors.sage, fontSize: 12),
        ),
        TextButton.icon(
          onPressed: () => _uploadCancellation?.cancel(),
          icon: const Icon(Icons.close),
          label: const Text('Cancel upload'),
        ),
      ],

      for (final media in [
        ..._preparedPhotos,
        ..._preparedVideos.map((video) => video.toPreparedMedia()),
      ])
        if (_uploadProgress[media.id]?.isFailed == true)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              '${media.fileName}: '
              '${_uploadProgress[media.id]?.errorMessage ?? 'Upload failed.'}',
              style: const TextStyle(color: Colors.redAccent, fontSize: 12),
            ),
          ),

      for (final media in [
        ..._preparedPhotos,
        ..._preparedVideos.map((video) => video.toPreparedMedia()),
      ])
        if (_uploadProgress[media.id]?.isFailed == true)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _saving || _uploadingMedia || _pickingMedia
                  ? null
                  : () => _retryMediaItem(media),
              icon: const Icon(Icons.refresh),
              label: Text('Retry ${media.fileName}'),
            ),
          ),

      const SizedBox(height: 20),

      const Text(
        'The property draft is saved before media upload. If an upload '
        'fails, the draft and prepared files are retained so you can retry '
        'without creating another property.',
        style: TextStyle(color: AppColors.champagne, fontSize: 12, height: 1.6),
      ),

      const SizedBox(height: 30),
      const Divider(),
      const SizedBox(height: 24),

      _review(),
    ];
  }

  Widget _imagePreview() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: AspectRatio(
        aspectRatio: 1.65,
        child: _previewUrl.isEmpty || _validUrl(_previewUrl) != null
            ? _mediaPlaceholder()
            : CachedNetworkImage(
                imageUrl: _previewUrl,
                fit: BoxFit.cover,
                placeholder: (_, _) {
                  return const PremiumSkeleton(height: 240, radius: 0);
                },
                errorWidget: (_, _, _) {
                  return _mediaPlaceholder(failed: true);
                },
              ),
      ),
    );
  }

  Widget _mediaPlaceholder({bool failed = false}) {
    return Container(
      decoration: const BoxDecoration(gradient: AppColors.emeraldGradient),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            failed
                ? Icons.broken_image_outlined
                : Icons.add_photo_alternate_outlined,
            color: AppColors.gold,
            size: 56,
          ),

          const SizedBox(height: 14),

          Text(
            failed
                ? 'Unable to load photograph'
                : 'Property photograph preview',
            style: const TextStyle(color: AppColors.sage, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _review() {
    final price = double.tryParse(_price.text.trim());

    final formattedPrice = price == null || !price.isFinite
        ? 'Not specified'
        : NumberFormat.currency(
            locale: 'en_PH',
            symbol: '\u20B1',
            decimalDigits: 0,
          ).format(price);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('LISTING SUMMARY', style: AppTheme.eyebrow()),

        const SizedBox(height: 12),

        Text(
          _title.text.trim().isEmpty ? 'Your property' : _title.text.trim(),
          style: AppTheme.editorial(fontSize: 30),
        ),

        const SizedBox(height: 20),

        _reviewRow('Property type', _type),

        _reviewRow('Location', _location.text.trim()),

        _reviewRow('Barangay', _barangay.text.trim()),

        _reviewRow('City', _city.text.trim()),

        _reviewRow('Province', ServiceAreaConfig.province),

        _reviewRow(
          'Map location',
          _propertyLocation?.formattedCoordinates ?? 'Not pinned',
        ),

        _reviewRow('Monthly rent', formattedPrice),

        _reviewRow('Total capacity', _totalSlots.text),

        _reviewRow('Available spaces', _availableSlots.text),

        _reviewRow('Amenities', '${_selectedAmenities.length} selected'),

        _reviewRow(
          'Listing status',
          widget.room?.isPublished == true ? 'Published' : 'Draft',
        ),

        const SizedBox(height: 20),

        Text(
          _editing
              ? 'Your existing publication status will be preserved.'
              : 'Your new property will be saved as a draft. '
                    'You can publish it from property management.',
          style: const TextStyle(
            color: AppColors.champagne,
            height: 1.7,
            fontSize: 13,
          ),
        ),
      ],
    );
  }

  Widget _reviewRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: AppColors.sage, fontSize: 13),
            ),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Text(
              value.isEmpty ? 'Not specified' : value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                color: AppColors.ivory,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrimaryAction() {
    final busy = _saving || _pickingMedia || _uploadingMedia;

    if (_step < 4) {
      return PremiumButton(
        label: 'Continue',
        icon: Icons.arrow_forward_rounded,
        onPressed: busy
            ? null
            : () {
                if (!_canManage) {
                  _message('Your owner account must be verified and active.');
                  return;
                }
                _next();
              },
      );
    }

    final label = _saving && _saveStatus.isNotEmpty
        ? _saveStatus
        : (_editing || _savedDraftId != null
              ? 'Save & manage media'
              : 'Save draft & manage media');

    return Row(
      children: [
        Expanded(
          child: PremiumButton(
            label: label,
            icon: Icons.save_outlined,
            loading: _saving,
            onPressed: busy
                ? null
                : () {
                    if (!_canManage) {
                      _message(
                        'Your owner account must be verified and active.',
                      );
                      return;
                    }
                    _save();
                  },
          ),
        ),
        const SizedBox(width: 8),
        PopupMenuButton<_SaveIntent>(
          enabled: !busy,
          tooltip: 'More save options',
          color: AppColors.elevated,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: AppColors.border),
          ),
          onSelected: (intent) {
            if (!_canManage) {
              _message('Your owner account must be verified and active.');
              return;
            }
            _save(intent: intent);
          },
          itemBuilder: (context) => [
            _saveMenuItem(
              intent: _SaveIntent.manageMedia,
              icon: Icons.photo_library_outlined,
              title: 'Save & manage media',
              subtitle: 'Continue adding photos, panoramas and tours',
            ),
            _saveMenuItem(
              intent: _SaveIntent.finishListing,
              icon: Icons.check_circle_outline,
              title: 'Save & finish listing',
              subtitle: 'Return to property management',
            ),
          ],
          child: Container(
            height: 56,
            width: 52,
            decoration: BoxDecoration(
              color: AppColors.elevated,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.gold),
            ),
            child: const Icon(
              Icons.keyboard_arrow_down_rounded,
              color: AppColors.gold,
            ),
          ),
        ),
      ],
    );
  }

  PopupMenuItem<_SaveIntent> _saveMenuItem({
    required _SaveIntent intent,
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return PopupMenuItem<_SaveIntent>(
      value: intent,
      child: Row(
        children: [
          Icon(icon, color: AppColors.gold, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(color: AppColors.sage, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _bottomActions() {
    return Material(
      color: AppColors.surface,
      child: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 850),
              child: Row(
                children: [
                  if (_step > 0) ...[
                    Expanded(
                      child: PremiumButton(
                        label: 'Previous',
                        outlined: true,
                        icon: Icons.arrow_back_rounded,
                        onPressed: _saving || _pickingMedia || _uploadingMedia
                            ? null
                            : _previous,
                      ),
                    ),

                    const SizedBox(width: 12),
                  ],

                  Expanded(flex: 2, child: _buildPrimaryAction()),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
