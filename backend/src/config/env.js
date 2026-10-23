const dotenv = require('dotenv');

/**
 * Single entry point for environment loading.
 *
 * A stale OS-level GEMINI_API_KEY silently shadowed .env and every Gemini call
 * returned 401. In development the project .env is the source of truth; in
 * production the injected environment wins and shadowing is reported instead.
 *
 * Must be required before anything that reads process.env (Gemini config,
 * scripts, tests).
 */
const isProduction = process.env.NODE_ENV === 'production';
const inheritedEnv = { ...process.env };
const envResult = dotenv.config({ override: !isProduction });

if (envResult.error) {
  console.warn('[WARN] .env tidak terbaca:', envResult.error.message);
}

if (envResult.parsed) {
  const shadowedKeys = Object.keys(envResult.parsed).filter(
    (key) => inheritedEnv[key] !== undefined && inheritedEnv[key] !== envResult.parsed[key]
  );
  if (shadowedKeys.length > 0) {
    console.warn(
      isProduction
        ? `[WARN] Environment platform menimpa .env untuk: ${shadowedKeys.join(', ')}.`
        : `[WARN] Environment OS menimpa .env untuk: ${shadowedKeys.join(', ')}. Nilai dari .env dipakai.`
    );
  }
}

module.exports = { isProduction };
