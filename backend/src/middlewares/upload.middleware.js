const multer = require('multer');
const path = require('path');
const { ApiError } = require('../utils/response.util');
const {
  cloudinary,
  CLOUDINARY_FOLDER,
  ensureCloudinaryConfigured,
} = require('../config/cloudinary');

const FIELD_SETTINGS = {
  avatar: {
    folder: 'avatars',
    transformation: { width: 400, height: 400, crop: 'fill', gravity: 'face', quality: 'auto' },
  },
  images: {
    folder: 'products',
    transformation: { width: 1200, crop: 'limit', quality: 'auto' },
  },
  image: {
    folder: 'products',
    transformation: { width: 1200, crop: 'limit', quality: 'auto' },
  },
  packingProof: {
    folder: 'orders/packing-proofs',
    transformation: { width: 1600, crop: 'limit', quality: 'auto' },
  },
  proof: {
    folder: 'orders/cod-proofs',
    transformation: { width: 1600, crop: 'limit', quality: 'auto' },
  },
  photo: {
    folder: 'reviews',
    transformation: { width: 1600, crop: 'limit', quality: 'auto' },
  },
};

const DEFAULT_SETTINGS = {
  folder: 'uploads',
  transformation: { width: 1600, crop: 'limit', quality: 'auto' },
};

function buildFolder(fieldname) {
  const settings = FIELD_SETTINGS[fieldname] || DEFAULT_SETTINGS;
  return path.posix.join(CLOUDINARY_FOLDER, settings.folder);
}

function buildTransformation(fieldname) {
  const settings = FIELD_SETTINGS[fieldname] || DEFAULT_SETTINGS;
  return settings.transformation;
}

class CloudinaryStorage {
  _handleFile(req, file, cb) {
    try {
      ensureCloudinaryConfigured();
    } catch (error) {
      return cb(error);
    }

    let settled = false;
    const finish = (error, result) => {
      if (settled) {
        return;
      }
      settled = true;
      cb(error, result);
    };

    const uploadStream = cloudinary.uploader.upload_stream(
      {
        folder: buildFolder(file.fieldname),
        resource_type: 'image',
        transformation: buildTransformation(file.fieldname),
        allowed_formats: ['jpg', 'jpeg', 'png', 'webp'],
        unique_filename: true,
      },
      (error, result) => {
        if (error) {
          console.error(`Cloudinary upload error (${file.fieldname}):`, error);
          return finish(new ApiError(502, 'UPLOAD_FAILED', 'Gagal mengunggah gambar. Silakan coba lagi.'));
        }

        return finish(null, {
          path: result.secure_url,
          secure_url: result.secure_url,
          public_id: result.public_id,
          filename: result.public_id,
          size: result.bytes,
          mimetype: file.mimetype,
        });
      },
    );

    uploadStream.on('error', (error) => {
      console.error(`Cloudinary upload stream error (${file.fieldname}):`, error);
      finish(new ApiError(502, 'UPLOAD_FAILED', 'Gagal mengunggah gambar. Silakan coba lagi.'));
    });

    file.stream.on('error', (error) => {
      uploadStream.destroy();
      finish(error);
    });

    file.stream.pipe(uploadStream);
  }

  _removeFile(req, file, cb) {
    if (!file.public_id) {
      return cb(null);
    }

    return cloudinary.uploader.destroy(
      file.public_id,
      { resource_type: 'image', invalidate: true },
      (error) => cb(error),
    );
  }
}

const fileFilter = (req, file, cb) => {
  const allowedExtensions = ['.jpg', '.jpeg', '.png', '.webp'];
  const ext = path.extname(file.originalname).toLowerCase();

  if (allowedExtensions.includes(ext)) {
    cb(null, true);
  } else {
    cb(new ApiError(400, 'INVALID_FILE', 'Hanya gambar dengan format JPG, JPEG, PNG, atau WEBP yang diperbolehkan.'));
  }
};

const upload = multer({
  storage: new CloudinaryStorage(),
  limits: {
    fileSize: 2 * 1024 * 1024,
  },
  fileFilter,
});

const uploadKyc = multer({
  storage: multer.memoryStorage(),
  limits: {
    fileSize: 2 * 1024 * 1024,
  },
  fileFilter,
});

// Query photos for visual search are embedded immediately and never stored.
const uploadSearch = multer({
  storage: multer.memoryStorage(),
  limits: {
    fileSize: 5 * 1024 * 1024,
  },
  fileFilter,
});

module.exports = {
  upload,
  uploadKyc,
  uploadSearch,
};
