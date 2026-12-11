export 'local_video_controller_unsupported.dart'
    if (dart.library.io) 'local_video_controller_io.dart'
    if (dart.library.js_interop) 'local_video_controller_web.dart';
