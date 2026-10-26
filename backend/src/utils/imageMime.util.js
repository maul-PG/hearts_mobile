const path = require('path');

const IMAGE_MIME_BY_EXTENSION = {
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.png': 'image/png',
  '.webp': 'image/webp',
};

function resolveImageMime(file) {
  if (file.mimetype && file.mimetype !== 'application/octet-stream') {
    return file.mimetype;
  }

  const extension = path.extname(file.originalname || '').toLowerCase();
  return IMAGE_MIME_BY_EXTENSION[extension] || 'image/jpeg';
}

module.exports = {
  IMAGE_MIME_BY_EXTENSION,
  resolveImageMime,
};
