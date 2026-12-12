'use strict';

// Build the Windows x64 executable from the Node runtime and app source.
const fs = require('node:fs');
const path = require('node:path');
const { execFileSync } = require('node:child_process');
const { inject } = require('postject');
const { version } = require('../package.json');

// The Node runtime's signature covers the original bytes. Clear the copied PE's
// certificate directory before injection. A new signature is applied after injection
// when a release signer is configured. The installed Node runtime is untouched.
function removeRuntimeSignature(exe) {
  // The copied runtime's Authenticode signature cannot cover the injected program.
  const handle = fs.openSync(exe, 'r+');
  try {
    const header = Buffer.alloc(4096);
    fs.readSync(handle, header, 0, header.length, 0);
    // PE stores the header offset at DOS offset 0x3c. Magic 0x20b identifies PE32+.
    const pe = header.readUInt32LE(0x3c);
    if (header.toString('ascii', pe, pe + 4) !== 'PE\0\0' || header.readUInt16LE(pe + 24) !== 0x20b) {
      throw new Error('Expected a Windows x64 PE executable.');
    }
    // In PE32+, data directories begin 112 bytes into the optional header. Entry 4
    // is the Authenticode certificate directory, which consists of two 32-bit fields.
    const certificateDirectory = pe + 24 + 112 + 8 * 4;
    fs.writeSync(handle, Buffer.alloc(8), 0, 8, certificateDirectory);
  } finally {
    fs.closeSync(handle);
  }
}

// Prepare a SEA blob with the same Node binary used as the host. Work in a staging
// directory and publish only after injection, optional signature verification, and
// a version smoke test. Remove temporary files if any step fails.
async function build() {
  if (process.platform !== 'win32' || process.arch !== 'x64') throw new Error('Build on Windows x64.');
  const dist = path.resolve('dist');
  fs.mkdirSync(dist, { recursive: true });
  const scratch = fs.mkdtempSync(path.join(dist, 'build-'));
  const exe = path.join(scratch, 'SendMemBox.exe');
  const blob = path.join(scratch, 'program.blob');
  const config = path.join(scratch, 'sea.json');
  try {
    fs.writeFileSync(config, JSON.stringify({
      main: path.resolve('sendmembox.cjs'), output: blob, disableExperimentalSEAWarning: true,
      assets: { 'desktop.ps1': path.resolve('desktop.ps1') },
      execArgv: ['--disable-warning=ExperimentalWarning'], execArgvExtension: 'none'
    }));
    execFileSync(process.execPath, ['--experimental-sea-config', config], { stdio: 'inherit' });
    fs.copyFileSync(process.execPath, exe);
    removeRuntimeSignature(exe);
    // Node's documented SEA resource name and sentinel identify the injected blob.
    await inject(exe, 'NODE_SEA_BLOB', fs.readFileSync(blob), {
      sentinelFuse: 'NODE_SEA_FUSE_fce680ab2cc467b6e072b8b5df1996b2'
    });
    // SignTool selects a certificate by its 40-character thumbprint. The build
    // leaves signing credentials in the Windows certificate store.
    const signer = process.env.SENDMEMBOX_SIGNER_THUMBPRINT;
    const signtool = process.env.SENDMEMBOX_SIGNTOOL;
    if (signer || signtool) {
      if (!/^[0-9a-f]{40}$/i.test(signer ?? '') || !signtool || !path.isAbsolute(signtool)) {
        throw new Error('Provide a certificate thumbprint and the absolute SignTool path.');
      }
      execFileSync(signtool, ['sign', '/fd', 'SHA256', '/sha1', signer, exe], { stdio: 'inherit' });
      execFileSync(signtool, ['verify', '/pa', exe], { stdio: 'inherit' });
    }
    execFileSync(exe, ['--version'], { stdio: 'inherit' });
    const artifact = path.join(dist, 'SendMemBox-' + version + '-win-x64.exe');
    fs.copyFileSync(exe, artifact);
    console.log(artifact);
  } finally {
    for (const file of [exe, blob, config]) if (fs.existsSync(file)) fs.unlinkSync(file);
    fs.rmdirSync(scratch);
  }
}

// Report build failures with a nonzero exit status for automation.
build().catch(error => {
  console.error(error.message);
  process.exitCode = 1;
});
