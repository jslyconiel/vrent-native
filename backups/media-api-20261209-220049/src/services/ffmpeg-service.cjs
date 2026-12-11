
const { execFile } = require('node:child_process');

const {
  VIDEO_POLICY,
} = require('../config/video-policy.cjs');

class VideoProcessingError extends Error {
  constructor(
    message,
    code = 'VIDEO_PROCESSING_FAILED',
    statusCode = 422
  ) {
    super(message);

    this.name = 'VideoProcessingError';
    this.code = code;
    this.statusCode = statusCode;
  }
}

function executeBinary(
  executable,
  args,
  timeout
) {
  return new Promise((resolve, reject) => {
    execFile(
      executable,
      args,
      {
        timeout,
        windowsHide: true,
        shell: false,
        maxBuffer: 2 * 1024 * 1024,
        killSignal: 'SIGKILL',
      },

      (error, stdout) => {
        if (error) {
          if (error.code === 'ENOENT') {
            reject(
              new VideoProcessingError(
                'Video processing dependency is unavailable.',
                'VIDEO_DEPENDENCY_MISSING',
                503
              )
            );

            return;
          }

          if (error.killed) {
            reject(
              new VideoProcessingError(
                'Video processing exceeded its time limit.',
                'VIDEO_PROCESSING_TIMEOUT'
              )
            );

            return;
          }

          reject(
            new VideoProcessingError(
              'The selected video could not be processed.'
            )
          );

          return;
        }

        resolve(stdout);
      }
    );
  });
}

async function checkVideoDependencies() {
  await executeBinary(
    VIDEO_POLICY.ffmpegPath,
    ['-version'],
    10000
  );

  await executeBinary(
    VIDEO_POLICY.ffprobePath,
    ['-version'],
    10000
  );

  return {
    ffmpegAvailable: true,
    ffprobeAvailable: true,
  };
}

async function probeVideo(filePath) {
  const output = await executeBinary(
    VIDEO_POLICY.ffprobePath,

    [
      '-v', 'error',

      '-protocol_whitelist', 'file',

      '-show_format',
      '-show_streams',

      '-print_format', 'json',

      '-i', filePath,
    ],

    VIDEO_POLICY.probeTimeoutMilliseconds
  );

  try {
    return JSON.parse(output);
  } catch {
    throw new VideoProcessingError(
      'Unable to read video metadata.',
      'INVALID_VIDEO_METADATA'
    );
  }
}

async function transcodeVideo({
  inputPath,
  outputPath,
}) {
  await executeBinary(
    VIDEO_POLICY.ffmpegPath,

    [
      '-hide_banner',
      '-loglevel', 'error',

      '-nostdin',
      '-y',

      '-protocol_whitelist', 'file',

      '-threads', '2',

      '-i', inputPath,

      '-map', '0:V:0',
      '-map', '0:a:0?',

      '-map_metadata', '-1',
      '-map_chapters', '-1',

      '-sn',
      '-dn',

      '-vf',
      'scale=w=min(1920\\,iw):h=min(1080\\,ih):' +
      'force_original_aspect_ratio=decrease:' +
      'force_divisible_by=2',

      '-c:v', 'libx264',

      '-preset', 'fast',
      '-crf', '24',

      '-pix_fmt', 'yuv420p',

      '-r', '30',

      '-threads', '2',

      '-c:a', 'aac',
      '-b:a', '128k',
      '-ac', '2',

      '-movflags', '+faststart',

      '-f', 'mp4',

      outputPath,
    ],

    VIDEO_POLICY.processingTimeoutMilliseconds
  );
}

module.exports = {
  VideoProcessingError,
  executeBinary,
  checkVideoDependencies,
  probeVideo,
  transcodeVideo,
};
