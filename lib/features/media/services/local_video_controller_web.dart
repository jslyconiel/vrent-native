import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

VideoPlayerController createLocalVideoController(XFile file) {
  final uri = Uri.parse(file.path);

  if (uri.scheme != 'blob') {
    throw UnsupportedError('Unsupported local video source.');
  }

  return VideoPlayerController.networkUrl(
    uri,

    videoPlayerOptions: VideoPlayerOptions(mixWithOthers: false),
  );
}
