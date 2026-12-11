import 'package:material_ui/material_ui.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../performance/performance_config.dart';
import '../theme/vrent_design.dart';

/// Only for genuinely public property images.
///
/// Private media and signed URLs must continue using
/// the existing secure media components.
class VRentOptimizedImage extends StatelessWidget {
  const VRentOptimizedImage({
    super.key,
    required this.imageUrl,
    this.width = double.infinity,
    this.height = 200,
    this.fit = BoxFit.cover,
    this.maximumDecodeWidth = PerformanceConfig.propertyImageWidth,
  });

  final String imageUrl;
  final double width;
  final double height;
  final BoxFit fit;
  final int maximumDecodeWidth;

  bool get _validPublicUrl {
    final uri = Uri.tryParse(imageUrl.trim());

    return uri != null &&
        uri.scheme == 'https' &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty &&
        !uri.hasQuery &&
        !uri.hasFragment;
  }

  Widget _placeholder({bool loading = false}) {
    return Container(
      width: width,
      height: height,
      color: VRentDesign.elevated,
      alignment: Alignment.center,
      child: loading
          ? const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                color: VRentDesign.gold,
                strokeWidth: 2,
              ),
            )
          : const Icon(
              Icons.image_not_supported_outlined,
              color: VRentDesign.sage,
              size: 32,
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_validPublicUrl) {
      return _placeholder();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final logicalWidth = width.isFinite
            ? width
            : constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;

        final decodeWidth = PerformanceConfig.imageDecodeWidth(
          logicalWidth: logicalWidth > 0 ? logicalWidth : 1,
          devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
          maximumWidth: maximumDecodeWidth,
        );

        return CachedNetworkImage(
          imageUrl: imageUrl.trim(),
          width: width,
          height: height,
          fit: fit,
          memCacheWidth: decodeWidth,
          maxWidthDiskCache: maximumDecodeWidth,
          fadeInDuration: PerformanceConfig.imageFadeDuration,
          fadeOutDuration: Duration.zero,
          placeholder: (context, url) => _placeholder(loading: true),
          errorWidget: (context, url, error) => _placeholder(),
        );
      },
    );
  }
}
