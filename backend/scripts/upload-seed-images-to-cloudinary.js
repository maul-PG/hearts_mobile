const path = require('path');
const fs = require('fs');

require('dotenv').config({ path: path.join(__dirname, '..', '.env') });

const { vestiaireCatalog } = require('../prisma/data/vestiaireCatalog');
const {
  cloudinary,
  CLOUDINARY_FOLDER,
} = require('../src/config/cloudinary');

const SOURCE_DIR = path.join(__dirname, '..', 'uploads', 'vestiaire');
const MAP_PATH = path.join(__dirname, '..', 'prisma', 'data', 'seedImageMap.json');
const EXTRA_FILES = ['black-wool-woolrich-coat-72628941-1_2.jpg'];
const UPLOAD_FOLDER = `${CLOUDINARY_FOLDER}/vestiaire`;
const TRANSFORMATION = { width: 1200, crop: 'limit', quality: 'auto' };

function loadExistingMap() {
  if (!fs.existsSync(MAP_PATH)) {
    return {};
  }

  try {
    const parsed = JSON.parse(fs.readFileSync(MAP_PATH, 'utf8'));
    return parsed && typeof parsed === 'object' ? parsed : {};
  } catch (error) {
    console.warn(`[WARN] Ignoring invalid ${path.basename(MAP_PATH)}: ${error.message}`);
    return {};
  }
}

function saveMap(map) {
  fs.writeFileSync(MAP_PATH, `${JSON.stringify(map, null, 2)}\n`);
}

async function main() {
  const files = [...new Set([...vestiaireCatalog.map((item) => item.file), ...EXTRA_FILES])];
  const map = loadExistingMap();

  let uploaded = 0;
  let skipped = 0;
  const failures = [];

  for (const [index, file] of files.entries()) {
    const label = `[${index + 1}/${files.length}]`;

    if (map[file]) {
      skipped += 1;
      console.log(`${label} skipped (mapped)       ${file}`);
      continue;
    }

    const localPath = path.join(SOURCE_DIR, file);
    if (!fs.existsSync(localPath)) {
      failures.push(file);
      console.error(`${label} FAILED (missing file)  ${file}`);
      continue;
    }

    try {
      const result = await cloudinary.uploader.upload(localPath, {
        folder: UPLOAD_FOLDER,
        public_id: path.parse(file).name,
        resource_type: 'image',
        transformation: TRANSFORMATION,
        overwrite: true,
        unique_filename: false,
        use_filename: false,
        invalidate: true,
      });

      map[file] = result.secure_url;
      saveMap(map);
      uploaded += 1;
      console.log(`${label} uploaded              ${file}`);
    } catch (error) {
      failures.push(file);
      console.error(`${label} FAILED                 ${file} -> ${error.message}`);
    }
  }

  console.log(`\nDone. uploaded=${uploaded} skipped=${skipped} failed=${failures.length}`);
  console.log(`Mapping written to ${path.relative(process.cwd(), MAP_PATH)}`);

  if (failures.length > 0) {
    console.error(`Re-run the script to retry: ${failures.join(', ')}`);
    process.exitCode = 1;
  }
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
