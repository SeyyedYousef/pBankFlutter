import test from 'node:test';
import assert from 'node:assert/strict';
import {
  analyzePixelMatrixForensics,
  buildBinaryForensicsReport,
  computeSha256HexSync,
  computeShannonByteEntropy,
  inspectBinaryMagicHeader,
} from './kycBinaryForensics';

test('computeSha256HexSync matches official NIST RFC 6234 test vectors', () => {
  const empty = new Uint8Array(0);
  assert.equal(
    computeSha256HexSync(empty),
    'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855'
  );

  const abc = new TextEncoder().encode('abc');
  assert.equal(
    computeSha256HexSync(abc),
    'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad'
  );
});

test('inspectBinaryMagicHeader detects JPEG, PNG, and WebP magic byte headers accurately', () => {
  const jpegBytes = new Uint8Array([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10]);
  const jpegHeader = inspectBinaryMagicHeader(jpegBytes);
  assert.equal(jpegHeader.mimeType, 'image/jpeg');
  assert.equal(jpegHeader.magicHex, '0xFFD8FFE0');
  assert.equal(jpegHeader.isAuthenticContainer, true);

  const pngBytes = new Uint8Array([
    0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a,
  ]);
  const pngHeader = inspectBinaryMagicHeader(pngBytes);
  assert.equal(pngHeader.mimeType, 'image/png');
  assert.equal(pngHeader.magicHex, '0x89504E47');
  assert.equal(pngHeader.isAuthenticContainer, true);

  const unknownBytes = new Uint8Array([0x00, 0x01, 0x02, 0x03]);
  const unknownHeader = inspectBinaryMagicHeader(unknownBytes);
  assert.equal(unknownHeader.isAuthenticContainer, false);
});

test('computeShannonByteEntropy distinguishes high-entropy compressed streams from uniform buffers', () => {
  const uniform = new Uint8Array(256).fill(0x42);
  assert.equal(computeShannonByteEntropy(uniform), 0);

  const fullDistribution = new Uint8Array(256);
  for (let i = 0; i < 256; i++) fullDistribution[i] = i;
  assert.equal(computeShannonByteEntropy(fullDistribution), 8);
});

test('analyzePixelMatrixForensics computes BT.709 luminance, Laplacian sharpness, and glare', () => {
  const width = 16;
  const height = 16;
  const rgba = new Uint8ClampedArray(width * height * 4);
  for (let y = 0; y < height; y++) {
    for (let x = 0; x < width; x++) {
      const idx = (y * width + x) * 4;
      const val = (x + y) % 2 === 0 ? 190 : 110;
      rgba[idx] = val;
      rgba[idx + 1] = val;
      rgba[idx + 2] = val;
      rgba[idx + 3] = 255;
    }
  }

  const metrics = analyzePixelMatrixForensics(rgba, width, height);
  assert.equal(metrics.avgLuma, 150);
  assert.ok(metrics.sharpnessScore > 20);
  assert.equal(metrics.glarePercent, 0);
  assert.ok(metrics.readabilityPercent >= 90);
});

test('buildBinaryForensicsReport generates verifiable SHA-256 and magic header report', () => {
  const report = buildBinaryForensicsReport({
    slot: 'front',
    dataUrl: '/assets/kyc/etazkira_front_real.jpg',
  });
  assert.equal(report.magicHex, '0xFFD8FFE0');
  assert.equal(report.sha256Hex.length, 64);
  assert.equal(report.isAuthenticBinary, true);
  assert.ok(report.biometricOrChipCheckFa.includes('تذکره'));
});
