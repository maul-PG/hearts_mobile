const nodemailer = require('nodemailer');

const gmailUser = process.env.GMAIL_USER;
const gmailAppPassword = process.env.GMAIL_APP_PASSWORD;

const isConfigured = Boolean(
  gmailUser &&
  gmailAppPassword &&
  gmailAppPassword !== 'your-gmail-app-password' &&
  gmailAppPassword.trim().length > 6
);

let transporter = null;

if (isConfigured) {
  transporter = nodemailer.createTransport({
    service: 'gmail',
    auth: {
      user: gmailUser,
      pass: gmailAppPassword,
    },
  });
  console.log(`📧 Nodemailer Gmail SMTP configured with user: ${gmailUser}`);
} else {
  console.log('ℹ️ Nodemailer: GMAIL_USER / GMAIL_APP_PASSWORD not configured. Using simulated mail transport.');
}

/**
 * Safety timeout wrapper (10 seconds as per NFR-13)
 */
function withTimeout(promise, ms = 10000) {
  let timer;
  const timeoutPromise = new Promise((_, reject) => {
    timer = setTimeout(() => reject(new Error('MAIL_DELIVERY_TIMEOUT')), ms);
  });
  return Promise.race([promise, timeoutPromise]).finally(() => clearTimeout(timer));
}

/**
 * Sends luxury Vestiaire Collective styled OTP verification email
 *
 * @param {Object} options
 * @param {string} options.to - Recipient email address
 * @param {string} options.otpCode - 6-digit verification code
 * @param {'REGISTER' | 'RESET_PASSWORD'} [options.purpose='REGISTER']
 * @returns {Promise<{ success: boolean, simulated: boolean, messageId?: string }>}
 */
async function sendOtpEmail({ to, otpCode, purpose = 'REGISTER' }) {
  const isRegister = purpose === 'REGISTER';
  const subject = isRegister
    ? `[Hearts Collective] Kode Verifikasi Pendaftaran: ${otpCode}`
    : `[Hearts Collective] Kode Atur Ulang Kata Sandi: ${otpCode}`;

  const purposeText = isRegister
    ? 'Terima kasih telah bergabung dengan Hearts Collective — platform preloved fashion kurasi terverifikasi. Gunakan kode verifikasi di bawah ini untuk menyelesaikan pendaftaran akun Anda.'
    : 'Kami menerima permintaan untuk mengatur ulang kata sandi akun Hearts Collective Anda. Gunakan kode verifikasi di bawah ini untuk melanjutkan.';

  const htmlBody = `
<!DOCTYPE html>
<html lang="id">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>${subject}</title>
</head>
<body style="margin: 0; padding: 0; background-color: #F5F5F2; font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, 'Helvetica Neue', Arial, sans-serif; color: #1E1E1E;">
  <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0" style="background-color: #F5F5F2; padding: 40px 15px;">
    <tr>
      <td align="center">
        <!-- Container Card -->
        <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0" style="max-width: 540px; background-color: #FFFFFF; border: 1px solid #E5E7EB; border-radius: 8px; overflow: hidden; box-shadow: 0 4px 12px rgba(0,0,0,0.03);">
          
          <!-- Header Branding -->
          <tr>
            <td style="padding: 32px 32px 24px 32px; text-align: center; border-bottom: 1px solid #F0F0EE;">
              <h1 style="margin: 0; font-size: 22px; font-weight: 800; letter-spacing: 3px; color: #1E1E1E; text-transform: uppercase;">
                HEARTS COLLECTIVE
              </h1>
              <p style="margin: 4px 0 0 0; font-size: 10px; font-weight: 600; letter-spacing: 2px; color: #71717A; text-transform: uppercase;">
                C2C Preloved Fashion & Digital Garment Passport
              </p>
            </td>
          </tr>

          <!-- Main Body -->
          <tr>
            <td style="padding: 32px 32px 24px 32px;">
              <p style="margin: 0 0 16px 0; font-size: 14px; line-height: 1.6; color: #1E1E1E;">
                Halo Pengguna Hearts,
              </p>
              <p style="margin: 0 0 24px 0; font-size: 14px; line-height: 1.6; color: #52525B;">
                ${purposeText}
              </p>

              <!-- OTP Code Box -->
              <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0" style="margin: 28px 0;">
                <tr>
                  <td align="center">
                    <div style="background-color: #1E1E1E; border: 1px solid #1E1E1E; border-radius: 6px; padding: 18px 24px; display: inline-block; min-width: 240px; text-align: center;">
                      <span style="font-size: 11px; letter-spacing: 2px; text-transform: uppercase; color: #D4AF37; display: block; margin-bottom: 6px; font-weight: 600;">
                        Kode Verifikasi OTP
                      </span>
                      <span style="font-size: 34px; font-weight: 800; letter-spacing: 10px; color: #FFFFFF; font-family: 'Courier New', Courier, monospace; display: block;">
                        ${otpCode}
                      </span>
                    </div>
                  </td>
                </tr>
              </table>

              <!-- Security Notice -->
              <div style="background-color: #F8F8F6; border-left: 3px solid #DB2124; padding: 14px 16px; margin: 24px 0; border-radius: 0 4px 4px 0;">
                <p style="margin: 0; font-size: 12px; line-height: 1.5; color: #3F3F46;">
                  <strong>Peringatan Keamanan:</strong> Kode ini hanya berlaku selama <strong>5 menit</strong>. Jangan pernah membagikan kode OTP ini kepada siapa pun, termasuk pihak yang mengatasnamakan Hearts Collective.
                </p>
              </div>

              <p style="margin: 24px 0 0 0; font-size: 13px; line-height: 1.5; color: #71717A;">
                Jika Anda tidak merasa melakukan permintaan ini, abaikan email ini. Akun Anda tetap aman.
              </p>
            </td>
          </tr>

          <!-- Footer -->
          <tr>
            <td style="padding: 24px 32px; background-color: #FAFAFA; border-top: 1px solid #F0F0EE; text-align: center;">
              <p style="margin: 0 0 6px 0; font-size: 11px; color: #A1A1AA; letter-spacing: 0.5px;">
                Hearts Collective — Curated in Blok M & Camden Archive
              </p>
              <p style="margin: 0; font-size: 10px; color: #A1A1AA;">
                Email ini dikirimkan secara otomatis oleh sistem kami. Harap jangan membalas email ini secara langsung.
              </p>
            </td>
          </tr>

        </table>
      </td>
    </tr>
  </table>
</body>
</html>
  `;

  if (isConfigured && transporter) {
    const mailOptions = {
      from: `"Hearts Collective" <${gmailUser}>`,
      to,
      subject,
      html: htmlBody,
    };

    try {
      const sendPromise = transporter.sendMail(mailOptions);
      const info = await withTimeout(sendPromise, 10000);
      console.log(`✅ [Nodemailer] OTP email successfully sent to ${to} (MessageID: ${info.messageId})`);
      return { success: true, simulated: false, messageId: info.messageId };
    } catch (err) {
      console.error(`⚠️ [Nodemailer] Failed to send email to ${to}:`, err.message);
      // Fallback response so user registration / reset password flow does not crash
      return { success: false, simulated: false, error: err.message };
    }
  } else {
    // Simulated delivery for local development & staging
    console.log(`📨 [Simulated Mailer] Email to: ${to} | Purpose: ${purpose} | OTP Code: [ ${otpCode} ]`);
    return { success: true, simulated: true };
  }
}

module.exports = {
  sendOtpEmail,
  isConfigured: () => isConfigured,
};
