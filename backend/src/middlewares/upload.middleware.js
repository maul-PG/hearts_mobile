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
    transformation: 'w_400,h_400,c_fill,g_face,q_auto',
  },
  images: {
    folder: 'products',
    transformation: 'w_1200,c_limit,q_auto',
  },
  image: {
    folder: 'products',
    transformation: 'w_1200,c_limit,q_auto',
  },
  packingProof: {
    folder: 'orders/packing-proofs',
    transformation: 'w_1600,c_limit,q_auto',
  },
  photo: {
    folder: 'reviews',
    transformation: 'w_1600,c_limit,q_auto',
  },
};

const DEFAULT_SETTINGS = {
  folder: 'uploads',
  transformation: 'w_1600,c_limit,q_auto',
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

module.exports = {
  upload,
  uploadKyc,
};
