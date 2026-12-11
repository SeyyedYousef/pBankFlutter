import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import test from 'node:test';

process.env.PBANK_SERVER_NO_LISTEN = '1';

const { resolveSafeBundleFile } = await import('../../server.ts');

test('resolveSafeBundleFile blocks sibling-directory prefix bypass, traversal, symlink escape, and malformed URI', () => {
  const tmpRoot = fs.mkdtempSync(path.join(os.tmpdir(), 'pbank-sec-test-'));
  const bundleDir = path.join(tmpRoot, 'flutter_preview');
  const siblingSecretDir = path.join(tmpRoot, 'flutter_preview_secret');
  const outsideFile = path.join(tmpRoot, 'outside.txt');

  fs.mkdirSync(bundleDir, { recursive: true });
  fs.mkdirSync(siblingSecretDir, { recursive: true });
  fs.writeFileSync(path.join(bundleDir, 'index.html'), '<html>ok</html>');
  fs.writeFileSync(path.join(siblingSecretDir, 'leak.json'), '{"secret":true}');
  fs.writeFileSync(outsideFile, 'TOP_SECRET');
  fs.symlinkSync(outsideFile, path.join(bundleDir, 'evil_link.txt'));

  try {
    // 1. Legitimate root index
    const okRes = resolveSafeBundleFile(bundleDir, '/');
    assert.equal(okRes.status, 'ok');
    assert.equal(okRes.relPath, 'index.html');

    // 2. Classic parent traversal
    const travRes = resolveSafeBundleFile(bundleDir, '/../outside.txt');
    assert.equal(travRes.status, 'forbidden');

    // 3. Sibling-directory prefix bypass (would bypass naive startsWith without trailing sep)
    const siblingRes = resolveSafeBundleFile(bundleDir, '/../flutter_preview_secret/leak.json');
    assert.equal(siblingRes.status, 'forbidden');

    // 4. Symlink escape outside bundle directory
    const symRes = resolveSafeBundleFile(bundleDir, '/evil_link.txt');
    assert.equal(symRes.status, 'forbidden');

    // 5. Malformed percent-encoding (URIError DoS prevention)
    const badUriRes = resolveSafeBundleFile(bundleDir, '/%E0%A4%A');
    assert.equal(badUriRes.status, 'bad_request');

    // 6. Null-byte injection
    const nullRes = resolveSafeBundleFile(bundleDir, '/index.html%00.png');
    assert.equal(nullRes.status, 'bad_request');

    // 7. Backslash traversal
    const backslashRes = resolveSafeBundleFile(bundleDir, '/..\\outside.txt');
    assert.equal(backslashRes.status, 'bad_request');
  } finally {
    fs.rmSync(tmpRoot, { recursive: true, force: true });
  }
});
