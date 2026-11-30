/**
 * Validates required environment variables at application startup.
 * Fails fast if any required production secrets are missing.
 */
export const validateConfig = (
  config: Record<string, unknown>,
): Record<string, unknown> => {
  const required = [
    'DATABASE_URL',
    'JWT_SECRET',
    'DARAJA_CONSUMER_KEY',
    'DARAJA_CONSUMER_SECRET',
    'DARAJA_PASSKEY',
    'DARAJA_CALLBACK_URL',
    'EMAIL_API_KEY',
  ];

  const missing: string[] = [];
  const weak: string[] = [];

  for (const key of required) {
    const value = config[key];
    if (!value || (typeof value === 'string' && value.trim() === '')) {
      missing.push(key);
    }
  }

  // Check JWT secret strength in production
  if (config['NODE_ENV'] === 'production') {
    const jwtSecret = config['JWT_SECRET'];
    if (typeof jwtSecret === 'string' && jwtSecret.length < 32) {
      weak.push('JWT_SECRET (must be at least 32 characters in production)');
    }
  }

  if (missing.length > 0) {
    throw new Error(
      `Missing required environment variables: ${missing.join(', ')}. ` +
      'Please check your .env configuration.',
    );
  }

  if (weak.length > 0) {
    throw new Error(
      `Weak or insecure configuration detected: ${weak.join(', ')}. ` +
      'Please update your .env configuration.',
    );
  }

  return config;
};