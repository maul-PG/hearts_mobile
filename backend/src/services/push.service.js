const jwt = require('jsonwebtoken');

const FCM_SCOPE = 'https://www.googleapis.com/auth/firebase.messaging';
const TOKEN_ENDPOINT = 'https://oauth2.googleapis.com/token';
const FCM_ENDPOINT = 'https://fcm.googleapis.com/v1/projects';

let cachedToken = null;
let cachedTokenExpiresAt = 0;
let warnedMissingConfig = false;

function readServiceAccount() {
  const raw = process.env.FCM_SERVICE_ACCOUNT_JSON;
  if (!raw) return null;
  try {
    const parsed = JSON.parse(raw);
    if (!parsed.project_id || !parsed.client_email || !parsed.private_key) {
      return null;
    }
    return parsed;
  } catch (error) {
    if (!warnedMissingConfig) {
      warnedMissingConfig = true;
      console.warn('FCM_SERVICE_ACCOUNT_JSON tidak valid, push notification dinonaktifkan.');
    }
    return null;
  }
}

async function getAccessToken(serviceAccount) {
  const now = Math.floor(Date.now() / 1000);
  if (cachedToken && now < cachedTokenExpiresAt - 60) {
    return cachedToken;
  }

  const assertion = jwt.sign(
    {
      iss: serviceAccount.client_email,
      scope: FCM_SCOPE,
      aud: TOKEN_ENDPOINT,
      iat: now,
      exp: now + 3600,
    },
    serviceAccount.private_key,
    { algorithm: 'RS256' }
  );

  const response = await fetch(TOKEN_ENDPOINT, {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion,
    }),
  });

  if (!response.ok) {
    const text = await response.text();
    throw new Error(`Gagal mendapatkan FCM access token: ${response.status} ${text}`);
  }

  const payload = await response.json();
  cachedToken = payload.access_token;
  cachedTokenExpiresAt = now + Number(payload.expires_in || 3600);
  return cachedToken;
}

function toStringData(data) {
  if (!data || typeof data !== 'object') return {};
  return Object.fromEntries(
    Object.entries(data)
      .filter(([, value]) => value !== null && value !== undefined)
      .map(([key, value]) => [key, String(value)])
  );
}

async function sendPushToUser(db, userId, { title, body, data = {} }) {
  const serviceAccount = readServiceAccount();
  if (!serviceAccount) return { sent: false, reason: 'FCM_NOT_CONFIGURED' };

  const user = await db.user.findUnique({
    where: { id: userId },
    select: { deviceToken: true },
  });
  if (!user?.deviceToken) return { sent: false, reason: 'NO_DEVICE_TOKEN' };

  try {
    const accessToken = await getAccessToken(serviceAccount);
    const response = await fetch(
      `${FCM_ENDPOINT}/${serviceAccount.project_id}/messages:send`,
      {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${accessToken}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          message: {
            token: user.deviceToken,
            notification: { title, body },
            data: toStringData(data),
          },
        }),
      }
    );

    if (!response.ok) {
      const text = await response.text();
      if (response.status === 404 || response.status === 400) {
        await db.user.updateMany({
          where: { id: userId, deviceToken: user.deviceToken },
          data: { deviceToken: null },
        });
      }
      console.warn(`FCM send gagal untuk user ${userId}: ${response.status} ${text}`);
      return { sent: false, reason: 'FCM_ERROR' };
    }

    return { sent: true };
  } catch (error) {
    console.warn(`FCM send error untuk user ${userId}:`, error.message);
    return { sent: false, reason: 'FCM_EXCEPTION' };
  }
}

module.exports = { sendPushToUser };
