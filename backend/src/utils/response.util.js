class ApiError extends Error {
  constructor(statusCode, code, message) {
    super(message);
    this.name = 'ApiError';
    this.statusCode = statusCode;
    this.code = code;
  }
}

const sendSuccess = (res, data, statusCode = 200) => {
  return res.status(statusCode).json({
    success: true,
    data: data !== undefined ? data : null,
    error: null,
  });
};

const sendError = (res, statusCode, code, message) => {
  return res.status(statusCode).json({
    success: false,
    data: null,
    error: {
      code,
      message,
    },
  });
};

module.exports = {
  ApiError,
  sendSuccess,
  sendError,
};
