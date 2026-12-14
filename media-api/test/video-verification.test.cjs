
const test = require('node:test');

const assert = require('node:assert/strict');

const {
  VIDEO_POLICY,
} = require('../src/config/video-policy.cjs');

const {
  validateVideoBuffer,
  parseFrameRate,
  validateVideoMetadata,
  verifyAndProcessVideo,
} = require(
  '../src/services/video-verification-service.cjs'
);

function createMetadata({
  duration = '120',
  width = 1920,
  height = 1080,
  codec = 'h264',
  frameRate = '30/1',
  format = 'mov,mp4,m4a,3gp,3g2,mj2',
} = {}) {
  return {
    format: {
      duration,
      format_name: format,
    },

    streams: [
      {
        codec_type: 'video',
        codec_name: codec,

        width,
        height,

        avg_frame_rate: frameRate,
      },

      {
        codec_type: 'audio',
        codec_name: 'aac',
      },
    ],
  };
}

test('video processing pipeline is ready', () => {
  assert.equal(
    VIDEO_POLICY.pipelineReady,
    true
  );
});

test('allows two videos per property', () => {
  assert.equal(
    VIDEO_POLICY.maximumVideosPerProperty,
    2
  );
});

test('maximum file size is 100 MiB', () => {
  assert.equal(
    VIDEO_POLICY.maximumFileBytes,
    100 * 1024 * 1024
  );
});

test('accepts an MP4 header', () => {
  const buffer = Buffer.alloc(32);

  buffer.write('ftyp', 4, 'ascii');

  assert.doesNotThrow(() => {
    validateVideoBuffer(buffer);
  });
});

test('rejects empty video buffer', () => {
  assert.throws(() => {
    validateVideoBuffer(Buffer.alloc(0));
  });
});

test('rejects non-buffer input', () => {
  assert.throws(() => {
    validateVideoBuffer('invalid');
  });
});

test('rejects incorrect video signature', () => {
  assert.throws(() => {
    validateVideoBuffer(Buffer.alloc(32));
  });
});

test('parses standard frame rate', () => {
  assert.equal(
    parseFrameRate('30/1'),
    30
  );
});

test('rejects invalid frame rate', () => {
  assert.equal(
    parseFrameRate('invalid'),
    0
  );
});

test('rejects zero frame rate denominator', () => {
  assert.equal(
    parseFrameRate('30/0'),
    0
  );
});

test('accepts valid video metadata', () => {
  const result = validateVideoMetadata(
    createMetadata()
  );

  assert.equal(result.width, 1920);
  assert.equal(result.height, 1080);
  assert.equal(result.durationSeconds, 120);
  assert.equal(result.codec, 'h264');
  assert.equal(result.hasAudio, true);
});

test('rejects video longer than five minutes', () => {
  assert.throws(() => {
    validateVideoMetadata(
      createMetadata({
        duration: '301',
      })
    );
  });
});

test('rejects video shorter than one second', () => {
  assert.throws(() => {
    validateVideoMetadata(
      createMetadata({
        duration: '0.5',
      })
    );
  });
});

test('rejects invalid duration', () => {
  assert.throws(() => {
    validateVideoMetadata(
      createMetadata({
        duration: 'invalid',
      })
    );
  });
});

test('rejects excessively large resolution', () => {
  assert.throws(() => {
    validateVideoMetadata(
      createMetadata({
        width: 8192,
      })
    );
  });
});

test('rejects excessively small resolution', () => {
  assert.throws(() => {
    validateVideoMetadata(
      createMetadata({
        width: 100,
      })
    );
  });
});

test('rejects unsupported codec', () => {
  assert.throws(() => {
    validateVideoMetadata(
      createMetadata({
        codec: 'unknown',
      })
    );
  });
});

test('rejects unsupported container', () => {
  assert.throws(() => {
    validateVideoMetadata(
      createMetadata({
        format: 'avi',
      })
    );
  });
});

test('rejects excessive frame rate', () => {
  assert.throws(() => {
    validateVideoMetadata(
      createMetadata({
        frameRate: '120/1',
      })
    );
  });
});

test('rejects missing video stream', () => {
  const metadata = createMetadata();

  metadata.streams = [];

  assert.throws(() => {
    validateVideoMetadata(metadata);
  });
});

test('rejects multiple video streams', () => {
  const metadata = createMetadata();

  metadata.streams.push(
    metadata.streams[0]
  );

  assert.throws(() => {
    validateVideoMetadata(metadata);
  });
});

test('disabled pipeline rejects processing', async () => {
  await assert.rejects(
    verifyAndProcessVideo({
      buffer: Buffer.alloc(32),
      expectedChecksum: 'a'.repeat(64),
    }),

    (error) => {
      return error.code === 'VIDEO_DISABLED';
    }
  );
});
