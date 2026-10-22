const { v2: cloudinary } = require('cloudinary');
const { ApiError } = require('../utils/response.util');

const CLOUDINARY_FOLDER = (process.env.CLOUDINARY_FOLDER || 'hearts')
  .replace(/^\/+|\/+$/g, '');

const cloudinaryConfig = {
  cloud_name: process.env.CLOUDINARY_CLOUD_NAME,
  api_key: process.env.CLOUDINARY_API_KEY,
  api_secret: process.env.CLOUDINARY_API_SECRET,
};

const isCloudinaryConfigured = Boolean(
  cloudinaryConfig.cloud_name && cloudinaryConfig.api_key && cloudinaryConfig.api_secret,
);

if (isCloudinaryConfigured) {
  cloudinary.config({
    ...cloudinaryConfig,
    secure: true,
  });
}

function ensureCloudinaryConfigured() {
  if (!isCloudinaryConfigured) {
    throw new ApiError(
      503,
      'MEDIA_NOT_CONFIGURED',
      'Layanan penyimpanan gambar belum dikonfigurasi pada server.',
    );
  }
}

function uploadBuffer(buffer, options = {}) {
  ensureCloudinaryConfigured();

  return new Promise((resolve, reject) => {
    const uploadStream = cloudinary.uploader.upload_stream(
      {
        resource_type: 'image',
        ...options,
      },
      (error, result) => {
        if (error) {
          console.error('Cloudinary upload error:', error);
          return reject(new ApiError(502, 'UPLOAD_FAILED', 'Gagal mengunggah gambar. Silakan coba lagi.'));
        }
        return resolve(result);
      },
    );

    uploadStream.end(buffer);
  });
}

function destroyAsset(publicId, options = {}) {
  if (!publicId) {
    return Promise.resolve(null);
  }

  return new Promise((resolve) => {
    cloudinary.uploader.destroy(
      publicId,
      { resource_type: 'image', invalidate: true, ...options },
      (error, result) => {
        if (error) {
          console.error('Cloudinary destroy error:', error);
        }
        resolve(result);
      },
    );
  });
}

module.exports = {
  cloudinary,
  CLOUDINARY_FOLDER,
  ensureCloudinaryConfigured,
  isCloudinaryConfigured,
  uploadBuffer,
  destroyAsset,
};
