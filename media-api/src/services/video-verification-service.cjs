
const fs = require('node:fs/promises');

const os = require('node:os');
const path = require('node:path');

const {
  createHash,
} = require('node:crypto');

const {
  VIDEO_POLICY,
} = require('../config/video-policy.cjs');

const {
  VideoProcessingError,
  probeVideo,
  transcodeVideo,
} = require('./ffmpeg-service.cjs');

function validateVideoBuffer(buffer) {
  if (!Buffer.isBuffer(buffer)) {
    throw new VideoProcessingError(
      'Invalid video data.',
      'INVALID_VIDEO_BUFFER'
    );
  }

  if (buffer.length < 16) {
    throw new VideoProcessingError(
      'The video file is invalid or empty.',
      'INVALID_VIDEO_FILE'
    );
  }

  if (
    buffer.length >
    VIDEO_POLICY.maximumFileBytes
  ) {
    throw new VideoProcessingError(
      'Video exceeds the maximum file size.',
      'VIDEO_FILE_TOO_LARGE',
      413
    );
  }

  const signature = buffer
    .subarray(4, 8)
    .toString('ascii');

  if (signature !== 'ftyp') {
    throw new VideoProcessingError(
      'Only supported MP4 files are accepted.',
      'INVALID_VIDEO_SIGNATURE'
    );
  }
}

function parseFrameRate(value) {
  if (typeof value !== 'string') {
    return 0;
  }

  const parts = value.split('/');

  if (parts.length !== 2) {
    return 0;
  }

  const numerator = Number(parts[0]);
  const denominator = Number(parts[1]);

  if (
    !Number.isFinite(numerator) ||
    !Number.isFinite(denominator) ||
    numerator <= 0 ||
    denominator <= 0
  ) {
    return 0;
  }

  return numerator / denominator;
}

function validateVideoMetadata(metadata) {
  if (
    !metadata ||
    !Array.isArray(metadata.streams) ||
    !metadata.format
  ) {
    throw new VideoProcessingError(
      'Video metadata is missing.',
      'INVALID_VIDEO_METADATA'
    );
  }

  const formats = String(
    metadata.format.format_name || ''
  ).split(',');

  if (!formats.includes('mp4')) {
    throw new VideoProcessingError(
      'Unsupported video container.',
      'INVALID_VIDEO_FORMAT'
    );
  }

  const videoStreams = metadata.streams.filter(
    (stream) =>
      stream.codec_type === 'video' &&
      stream.disposition?.attached_pic !== 1
  );

  if (videoStreams.length !== 1) {
    throw new VideoProcessingError(
      'Exactly one video stream is required.',
      'INVALID_VIDEO_STREAM'
    );
  }

  const video = videoStreams[0];

  const supportedCodecs = [
    'h264',
    'hevc',
    'mpeg4',
  ];

  if (!supportedCodecs.includes(video.codec_name)) {
    throw new VideoProcessingError(
      'Unsupported video codec.',
      'INVALID_VIDEO_CODEC'
    );
  }

  const duration = Number(
    metadata.format.duration
  );

  const width = Number(video.width);
  const height = Number(video.height);

  if (
    !Number.isFinite(duration) ||
    duration < VIDEO_POLICY.minimumDurationSeconds ||
    duration > VIDEO_POLICY.maximumDurationSeconds
  ) {
    throw new VideoProcessingError(
      'Video duration must be between ' +
      'one second and five minutes.',
      'INVALID_VIDEO_DURATION'
    );
  }

  if (
    !Number.isInteger(width) ||
    !Number.isInteger(height) ||

    width < VIDEO_POLICY.minimumWidth ||
    height < VIDEO_POLICY.minimumHeight ||

    width > VIDEO_POLICY.maximumDimension ||
    height > VIDEO_POLICY.maximumDimension
  ) {
    throw new VideoProcessingError(
      'Unsupported video resolution.',
      'INVALID_VIDEO_DIMENSIONS'
    );
  }

  const frameRate = parseFrameRate(
    video.avg_frame_rate
  );

  if (
    frameRate <= 0 ||
    frameRate > VIDEO_POLICY.maximumFrameRate
  ) {
    throw new VideoProcessingError(
      'Unsupported video frame rate.',
      'INVALID_VIDEO_FRAME_RATE'
    );
  }

  return {
    durationSeconds: Math.ceil(duration),

    width,
    height,
    frameRate,

    codec: video.codec_name,

    hasAudio: metadata.streams.some(
      (stream) =>
        stream.codec_type === 'audio'
    ),
  };
}

let processing = false;

async function verifyAndProcessVideo({
  buffer,
  expectedChecksum,
}) {
  if (!VIDEO_POLICY.enabled) {
    throw new VideoProcessingError(
      'Video processing is currently disabled.',
      'VIDEO_DISABLED',
      503
    );
  }

  validateVideoBuffer(buffer);

  if (
    typeof expectedChecksum !== 'string' ||
    !/^[a-f0-9]{64}$/i.test(expectedChecksum)
  ) {
    throw new VideoProcessingError(
      'Invalid video checksum.',
      'INVALID_VIDEO_CHECKSUM'
    );
  }

  const actualChecksum = createHash('sha256')
    .update(buffer)
    .digest('hex');

  if (
    actualChecksum !==
    expectedChecksum.toLowerCase()
  ) {
    throw new VideoProcessingError(
      'Video integrity verification failed.',
      'VIDEO_CHECKSUM_MISMATCH'
    );
  }

  if (processing) {
    throw new VideoProcessingError(
      'Video processing is temporarily busy.',
      'VIDEO_PROCESSING_BUSY',
      503
    );
  }

  processing = true;

  let directory;

  try {
    directory = await fs.mkdtemp(
      path.join(os.tmpdir(), 'vrent-video-')
    );

    const inputPath = path.join(
      directory,
      'input.mp4'
    );

    const outputPath = path.join(
      directory,
      'output.mp4'
    );

    await fs.writeFile(
      inputPath,
      buffer,
      {
        flag: 'wx',
        mode: 0o600,
      }
    );

    const sourceMetadata = await probeVideo(
      inputPath
    );

    validateVideoMetadata(sourceMetadata);

    await transcodeVideo({
      inputPath,
      outputPath,
    });

    const outputStats = await fs.stat(
      outputPath
    );

    if (
      outputStats.size <= 0 ||
      outputStats.size >
        VIDEO_POLICY.maximumFileBytes
    ) {
      throw new VideoProcessingError(
        'Processed video exceeds storage limits.',
        'PROCESSED_VIDEO_TOO_LARGE'
      );
    }

    const outputMetadata = await probeVideo(
      outputPath
    );

    const verifiedMetadata =
      validateVideoMetadata(outputMetadata);

    if (
      verifiedMetadata.codec !== 'h264' ||
      verifiedMetadata.width > 1920 ||
      verifiedMetadata.height > 1080
    ) {
      throw new VideoProcessingError(
        'Processed video does not meet requirements.',
        'INVALID_PROCESSED_VIDEO'
      );
    }

    const processedBuffer = await fs.readFile(
      outputPath
    );

    validateVideoBuffer(processedBuffer);

    return {
      buffer: processedBuffer,

      contentType: 'video/mp4',
      extension: 'mp4',

      fileSize: processedBuffer.length,

      width: verifiedMetadata.width,
      height: verifiedMetadata.height,

      durationSeconds:
        verifiedMetadata.durationSeconds,

      frameRate:
        verifiedMetadata.frameRate,

      codec: verifiedMetadata.codec,

      checksum: createHash('sha256')
        .update(processedBuffer)
        .digest('hex'),
    };
  } finally {
    try {
      if (directory) {
        await fs.rm(directory, {
          recursive: true,
          force: true,
        });
      }
    } finally {
      processing = false;
    }
  }
}

module.exports = {
  validateVideoBuffer,
  parseFrameRate,
  validateVideoMetadata,
  verifyAndProcessVideo,
};
