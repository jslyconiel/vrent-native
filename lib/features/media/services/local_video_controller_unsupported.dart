import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

VideoPlayerController createLocalVideoController(XFile file) {
  throw UnsupportedError(
    'Local video playback is not supported '
    'on this platform.',
  );
}
