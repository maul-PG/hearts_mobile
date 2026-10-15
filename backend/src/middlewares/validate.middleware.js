const { sendError } = require('../utils/response.util');

function validateBody(schema) {
  return (req, res, next) => {
    try {
      const parsed = schema.parse(req.body);
      req.body = parsed;
      next();
    } catch (err) {
      const firstIssue = err.errors?.[0];
      const message = firstIssue
        ? `${firstIssue.path.join('.')}: ${firstIssue.message}`
        : 'Format data permintaan tidak valid.';
      return sendError(res, 400, 'VALIDATION_ERROR', message);
    }
  };
}

function validateQuery(schema) {
  return (req, res, next) => {
    try {
      const parsed = schema.parse(req.query);
      req.query = parsed;
      next();
    } catch (err) {
      const firstIssue = err.errors?.[0];
      const message = firstIssue
        ? `${firstIssue.path.join('.')}: ${firstIssue.message}`
        : 'Parameter query tidak valid.';
      return sendError(res, 400, 'VALIDATION_ERROR', message);
    }
  };
}

module.exports = {
  validateBody,
  validateQuery,
};
