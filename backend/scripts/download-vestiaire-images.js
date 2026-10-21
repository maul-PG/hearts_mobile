const fs = require('fs');
const path = require('path');
const { execFile } = require('child_process');
const { promisify } = require('util');
const { vestiaireCatalog, buildRemoteImageUrl } = require('../prisma/data/vestiaireCatalog');

const execFileAsync = promisify(execFile);

const OUTPUT_DIR = path.join(__dirname, '..', 'uploads', 'vestiaire');
const EXTRA_FILES = ['black-wool-woolrich-coat-72628941-1_2.jpg'];
const BROWSER_HEADERS = [
  '-A',
  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
  '-H',
  'Accept: image/avif,image/webp,image/apng,image/*,*/*;q=0.8',
  '-H',
  'Referer: https://us.vestiairecollective.com/',
  '-H',
  'Sec-Fetch-Dest: image',
  '-H',
  'Sec-Fetch-Mode: no-cors',
  '-H',
  'Sec-Fetch-Site: cross-site',
];
const MAX_ATTEMPTS = 4;

async function downloadFile(file) {
  const destination = path.join(OUTPUT_DIR, file);

  if (fs.existsSync(destination) && fs.statSync(destination).size > 1024) {
    return 'skipped';
  }

  for (let attempt = 1; attempt <= MAX_ATTEMPTS; attempt += 1) {
    try {
      await execFileAsync(
        'curl',
        ['-s', '-S', '-f', '-L', '--max-time', '30', ...BROWSER_HEADERS, '-o', destination, buildRemoteImageUrl(file)],
        { windowsHide: true },
      );

      const size = fs.existsSync(destination) ? fs.statSync(destination).size : 0;
      if (size > 1024) {
        return `downloaded (${size} bytes)`;
      }

      throw new Error('empty response');
    } catch (error) {
      if (fs.existsSync(destination)) {
        fs.unlinkSync(destination);
      }
      if (attempt === MAX_ATTEMPTS) {
        throw new Error(`failed after ${MAX_ATTEMPTS} attempts: ${error.message}`);
      }
      await new Promise((resolve) => setTimeout(resolve, 3000 * attempt));
    }
  }

  return 'failed';
}

async function main() {
  fs.mkdirSync(OUTPUT_DIR, { recursive: true });

  const files = [...new Set([...vestiaireCatalog.map((item) => item.file), ...EXTRA_FILES])];
  const failures = [];
  let downloaded = 0;
  let skipped = 0;

  for (const [index, file] of files.entries()) {
    try {
      const status = await downloadFile(file);
      if (status === 'skipped') {
        skipped += 1;
      } else {
        downloaded += 1;
      }
      console.log(`[${index + 1}/${files.length}] ${status.padEnd(24)} ${file}`);
    } catch (error) {
      failures.push(file);
      console.error(`[${index + 1}/${files.length}] FAILED                   ${file} -> ${error.message}`);
    }
    await new Promise((resolve) => setTimeout(resolve, 500));
  }

  console.log(`\nDone. downloaded=${downloaded} skipped=${skipped} failed=${failures.length}`);
  if (failures.length > 0) {
    console.error(`Re-run the script to retry: ${failures.join(', ')}`);
    process.exitCode = 1;
  }
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
