import {
  BadRequestException,
  Injectable,
  Logger,
  ServiceUnavailableException,
} from '@nestjs/common';

export interface DarajaStkResult {
  merchantRequestId: string;
  checkoutRequestId: string;
  responseDescription: string;
}

export interface DarajaQueryResult {
  isPending: boolean;
  resultCode: number;
  resultDescription: string;
  checkoutRequestId?: string;
  merchantRequestId?: string;
  amount?: number;
  phoneNumber?: string;
  receiptNumber?: string;
}

const PAID_OVERRIDE_AMOUNT_KES = 20;

const DARAJA_REQUIRED_FIELDS = [
  'DARAJA_BASE_URL',
  'DARAJA_CONSUMER_KEY',
  'DARAJA_CONSUMER_SECRET',
  'DARAJA_SHORTCODE',
  'DARAJA_PASSKEY',
  'DARAJA_CALLBACK_URL',
];

export function mapResultCodeToDescription(code: number): string {
  switch (code) {
    case 0:
      return 'Payment confirmed successfully.';
    case 1:
      return 'Insufficient M-Pesa account balance.';
    case 1032:
      return 'Payment request was cancelled by the user.';
    case 2001:
      return 'Incorrect M-Pesa PIN or invalid initiator information.';
    case 1037:
      return 'M-Pesa prompt timed out. Could not reach user phone.';
    case 1025:
      return 'Unable to send push prompt to the phone.';
    default:
      return `Payment failed (M-Pesa code ${code}).`;
  }
}

/**
 * Validates Daraja configuration at module initialization.
 * Throws if payment functionality is enabled but credentials are missing.
 */
export function validateDarajaConfiguration(isPaymentEnabled: boolean = true): void {
  if (!isPaymentEnabled) {
    console.log('[DARAJA_CONFIG] Payment functionality is disabled.');
    return;
  }

  const missing: string[] = [];
  for (const field of DARAJA_REQUIRED_FIELDS) {
    const value = process.env[field];
    if (!value || value.trim() === '' || value.includes('YOUR_') || value.includes('<CHANGE_ME>')) {
      missing.push(field);
    }
  }

  if (missing.length > 0) {
    throw new Error(
      `Daraja payment configuration incomplete. Missing or placeholder values for: ${missing.join(', ')}. Either set valid credentials or disable payments.`,
    );
  }

  // Validate callback URL is HTTPS
  const callbackUrl = process.env.DARAJA_CALLBACK_URL!;
  try {
    const uri = new URL(callbackUrl);
    if (uri.protocol !== 'https:') {
      throw new Error('Callback URL must use HTTPS.');
    }
  } catch (e) {
    throw new Error(`Invalid DARAJA_CALLBACK_URL: ${(e as Error).message}`);
  }

  // Validate base URL
  const baseUrl = process.env.DARAJA_BASE_URL!;
  if (!baseUrl.startsWith('https://')) {
    console.warn(
      '[DARAJA_CONFIG] Warning: Daraja base URL should be HTTPS for production.',
    );
  }

  console.log('[DARAJA_CONFIG] Daraja configuration validated successfully.');
}

@Injectable()
export class DarajaClient {
  private readonly logger = new Logger(DarajaClient.name);
  private readonly baseUrl: string;
  private readonly consumerKey: string;
  private readonly consumerSecret: string;
  private readonly shortcode: string;
  private readonly passkey: string;
  private readonly callbackUrl: string;

  private cachedToken: string | null = null;
  private tokenExpiresAt = 0;

  constructor() {
    const isPaymentEnabled = process.env.ENABLE_PAYMENTS !== 'false';

    this.baseUrl = process.env.DARAJA_BASE_URL ?? 'https://sandbox.safaricom.co.ke';
    this.consumerKey = process.env.DARAJA_CONSUMER_KEY ?? '';
    this.consumerSecret = process.env.DARAJA_CONSUMER_SECRET ?? '';
    this.shortcode = process.env.DARAJA_SHORTCODE ?? '';
    this.passkey = process.env.DARAJA_PASSKEY ?? '';
    this.callbackUrl =
      process.env.DARAJA_CALLBACK_URL ??
      '';

    // Log initialization status (without exposing secrets)
    if (!isPaymentEnabled) {
      this.logger.log('Daraja client initialized in DISABLED mode.');
    } else if (
      !this.consumerKey ||
      !this.consumerSecret ||
      !this.shortcode ||
      !this.passkey ||
      !this.callbackUrl
    ) {
      this.logger.error('Daraja client initialized with MISSING credentials. Payment operations will fail.');
    } else {
      this.logger.log('Daraja client initialized with credentials.');
    }
  }

  private requireConfig(): void {
    if (!this.consumerKey || !this.consumerSecret || !this.shortcode || !this.passkey) {
      throw new ServiceUnavailableException(
        'M-Pesa payment service is not properly configured. Check server environment variables.',
      );
    }
    if (!this.callbackUrl) {
      throw new ServiceUnavailableException(
        'M-Pesa callback URL is not configured. Set DARAJA_CALLBACK_URL.',
      );
    }
  }

  private timestamp(): string {
    const now = new Date();
    const parts = [
      now.getFullYear(),
      now.getMonth() + 1,
      now.getDate(),
      now.getHours(),
      now.getMinutes(),
      now.getSeconds(),
    ].map((value) => value.toString().padStart(2, '0'));
    return parts.join('');
  }

  private async accessToken(): Promise<string> {
    this.requireConfig();
    const now = Date.now();
    if (this.cachedToken && now < this.tokenExpiresAt - 60000) {
      return this.cachedToken;
    }

    const credentials = Buffer.from(
      `${this.consumerKey}:${this.consumerSecret}`,
    ).toString('base64');
    const response = await fetch(
      `${this.baseUrl}/oauth/v1/generate?grant_type=client_credentials`,
      {
        headers: { Authorization: `Basic ${credentials}` },
        signal: AbortSignal.timeout(10000),
      },
    );
    if (!response.ok) {
      const errorText = await response.text().catch(() => '');
      this.logger.error(
        `M-Pesa OAuth failed with HTTP ${response.status}: ${errorText}`,
      );
      throw new ServiceUnavailableException('M-Pesa authentication failed.');
    }
    const data = (await response.json()) as {
      access_token?: string;
      expires_in?: string;
    };
    if (!data.access_token)
      throw new ServiceUnavailableException(
        'M-Pesa authentication response was invalid.',
      );

    const ttlSeconds = parseInt(data.expires_in ?? '3599', 10);
    this.cachedToken = data.access_token;
    this.tokenExpiresAt = now + ttlSeconds * 1000;

    return data.access_token;
  }

  async initiateStkPush(
    phoneNumber: string,
    amount: number,
    accountReference: string,
  ): Promise<DarajaStkResult> {
    if (amount !== PAID_OVERRIDE_AMOUNT_KES) {
      throw new BadRequestException('Paid overrides must cost exactly KES 20.');
    }

    const token = await this.accessToken();
    const timestamp = this.timestamp();
    const password = Buffer.from(
      `${this.shortcode}${this.passkey}${timestamp}`,
    ).toString('base64');
    const maskedPhone =
      phoneNumber.length >= 7
        ? `${phoneNumber.slice(0, 4)}***${phoneNumber.slice(-3)}`
        : phoneNumber;
    this.logger.log(
      `Initiating STK Push to ${maskedPhone} for KES ${amount} (Ref: ${accountReference})`,
    );

    const response = await fetch(
      `${this.baseUrl}/mpesa/stkpush/v1/processrequest`,
      {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${token}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          BusinessShortCode: this.shortcode,
          Password: password,
          Timestamp: timestamp,
          TransactionType: 'CustomerPayBillOnline',
          Amount: amount,
          PartyA: phoneNumber,
          PartyB: this.shortcode,
          PhoneNumber: phoneNumber,
          CallBackURL: this.callbackUrl,
          AccountReference: accountReference,
          TransactionDesc: 'OKOA SEM paid schedule override',
        }),
        signal: AbortSignal.timeout(15000),
      },
    );
    const data = (await response.json().catch(() => ({}))) as Record<
      string,
      unknown
    >;
    if (
      !response.ok ||
      typeof data.CheckoutRequestID !== 'string' ||
      data.CheckoutRequestID.trim().length === 0 ||
      typeof data.MerchantRequestID !== 'string' ||
      data.MerchantRequestID.trim().length === 0
    ) {
      this.logger.warn(
        `Daraja STK initiation failed with HTTP ${response.status}: ${JSON.stringify(data)}`,
      );
      throw new ServiceUnavailableException(
        'M-Pesa could not start the payment request.',
      );
    }
    this.logger.log(
      `STK Push dispatched successfully. CheckoutRequestID: ${data.CheckoutRequestID}`,
    );
    return {
      merchantRequestId: data.MerchantRequestID,
      checkoutRequestId: data.CheckoutRequestID,
      responseDescription:
        typeof data.ResponseDescription === 'string'
          ? data.ResponseDescription
          : 'STK Push sent.',
    };
  }

  async queryStkPush(checkoutRequestId: string): Promise<DarajaQueryResult> {
    const token = await this.accessToken();
    const timestamp = this.timestamp();
    const password = Buffer.from(
      `${this.shortcode}${this.passkey}${timestamp}`,
    ).toString('base64');
    const response = await fetch(
      `${this.baseUrl}/mpesa/stkpushquery/v1/query`,
      {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${token}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          BusinessShortCode: this.shortcode,
          Password: password,
          Timestamp: timestamp,
          CheckoutRequestID: checkoutRequestId,
        }),
        signal: AbortSignal.timeout(15000),
      },
    );
    const data = (await response.json().catch(() => ({}))) as Record<
      string,
      unknown
    >;

    // Safaricom returns HTTP 500 or error when transaction is still processing by user
    const errorCode = typeof data.errorCode === 'string' ? data.errorCode : '';
    const errorMessage =
      typeof data.errorMessage === 'string' ? data.errorMessage : '';
    if (
      errorCode === '500.001.1001' ||
      errorMessage.toLowerCase().includes('being processed') ||
      errorMessage.toLowerCase().includes('is being processed')
    ) {
      return {
        isPending: true,
        resultCode: -1,
        resultDescription: 'Transaction is currently being processed by user.',
      };
    }

    if (!response.ok) {
      this.logger.warn(
        `Daraja query returned HTTP ${response.status}: ${JSON.stringify(data)}`,
      );
      throw new ServiceUnavailableException(
        'M-Pesa status could not be reconciled.',
      );
    }

    const rawResultCode = data.ResultCode;
    const hasResultCode =
      (typeof rawResultCode === 'string' && rawResultCode.trim().length > 0) ||
      typeof rawResultCode === 'number';
    const resultCode = Number(rawResultCode);
    if (!hasResultCode || !Number.isInteger(resultCode)) {
      throw new ServiceUnavailableException(
        'M-Pesa status response did not contain a valid ResultCode.',
      );
    }

    const returnedCheckoutId =
      typeof data.CheckoutRequestID === 'string'
        ? data.CheckoutRequestID
        : undefined;
    const returnedMerchantId =
      typeof data.MerchantRequestID === 'string'
        ? data.MerchantRequestID
        : undefined;
    if (
      returnedCheckoutId === undefined ||
      (data.MerchantRequestID !== undefined && returnedMerchantId === undefined)
    ) {
      throw new ServiceUnavailableException(
        'M-Pesa status response did not contain a valid CheckoutRequestID.',
      );
    }

    const responseCode = data.ResponseCode;
    if (
      responseCode !== undefined &&
      responseCode !== 0 &&
      responseCode !== '0'
    ) {
      throw new ServiceUnavailableException(
        'M-Pesa status query was not accepted by Safaricom.',
      );
    }

    const amountValue = Object.prototype.hasOwnProperty.call(data, 'Amount')
      ? data.Amount
      : data.amount;
    if (
      amountValue !== undefined &&
      amountValue !== null &&
      typeof amountValue !== 'number' &&
      typeof amountValue !== 'string'
    ) {
      throw new ServiceUnavailableException(
        'M-Pesa status response contained an invalid amount.',
      );
    }
    if (amountValue === null) {
      throw new ServiceUnavailableException(
        'M-Pesa status response contained an invalid amount.',
      );
    }
    const amount = amountValue === undefined ? undefined : Number(amountValue);
    if (
      amountValue !== undefined &&
      (!Number.isFinite(amount) || amount! < 0)
    ) {
      throw new ServiceUnavailableException(
        'M-Pesa status response contained an invalid amount.',
      );
    }
    const phoneValue = Object.prototype.hasOwnProperty.call(data, 'PhoneNumber')
      ? data.PhoneNumber
      : data.phoneNumber;
    if (
      phoneValue !== undefined &&
      typeof phoneValue !== 'string' &&
      typeof phoneValue !== 'number'
    ) {
      throw new ServiceUnavailableException(
        'M-Pesa status response contained an invalid phone number.',
      );
    }

    return {
      isPending: false,
      resultCode,
      resultDescription:
        typeof data.ResultDesc === 'string' && data.ResultDesc.length > 0
          ? data.ResultDesc
          : mapResultCodeToDescription(resultCode),
      checkoutRequestId: returnedCheckoutId,
      merchantRequestId: returnedMerchantId,
      amount,
      phoneNumber:
        typeof phoneValue === 'string' || typeof phoneValue === 'number'
          ? String(phoneValue)
          : undefined,
      receiptNumber:
        typeof data.MpesaReceiptNumber === 'string'
          ? data.MpesaReceiptNumber
          : undefined,
    };
  }
}
