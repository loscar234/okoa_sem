import { Injectable, Logger, ServiceUnavailableException } from '@nestjs/common';

export interface DarajaStkResult {
  merchantRequestId: string;
  checkoutRequestId: string;
  responseDescription: string;
}

export interface DarajaQueryResult {
  isPending: boolean;
  resultCode: number;
  resultDescription: string;
  receiptNumber?: string;
}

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

@Injectable()
export class DarajaClient {
  private readonly logger = new Logger(DarajaClient.name);
  private readonly baseUrl = process.env.DARAJA_BASE_URL ?? 'https://sandbox.safaricom.co.ke';
  private readonly consumerKey = process.env.DARAJA_CONSUMER_KEY ?? '';
  private readonly consumerSecret = process.env.DARAJA_CONSUMER_SECRET ?? '';
  private readonly shortcode = process.env.DARAJA_SHORTCODE ?? '';
  private readonly passkey = process.env.DARAJA_PASSKEY ?? '';
  private readonly callbackUrl =
    process.env.DARAJA_CALLBACK_URL ??
    'https://october-claim-factsheet.ngrok-free.dev/payments/daraja/callback';

  private cachedToken: string | null = null;
  private tokenExpiresAt = 0;

  private requireConfig(): void {
    if (!this.consumerKey || !this.consumerSecret || !this.shortcode || !this.passkey || !this.callbackUrl) {
      throw new ServiceUnavailableException('M-Pesa payment service is not configured.');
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

    const credentials = Buffer.from(`${this.consumerKey}:${this.consumerSecret}`).toString('base64');
    const response = await fetch(`${this.baseUrl}/oauth/v1/generate?grant_type=client_credentials`, {
      headers: { Authorization: `Basic ${credentials}` },
      signal: AbortSignal.timeout(10000),
    });
    if (!response.ok) {
      const errorText = await response.text().catch(() => '');
      this.logger.error(`M-Pesa OAuth failed with HTTP ${response.status}: ${errorText}`);
      throw new ServiceUnavailableException('M-Pesa authentication failed.');
    }
    const data = (await response.json()) as { access_token?: string; expires_in?: string };
    if (!data.access_token) throw new ServiceUnavailableException('M-Pesa authentication response was invalid.');

    const ttlSeconds = parseInt(data.expires_in ?? '3599', 10);
    this.cachedToken = data.access_token;
    this.tokenExpiresAt = now + ttlSeconds * 1000;

    return data.access_token;
  }

  async initiateStkPush(phoneNumber: string, amount: number, accountReference: string): Promise<DarajaStkResult> {
    const token = await this.accessToken();
    const timestamp = this.timestamp();
    const password = Buffer.from(`${this.shortcode}${this.passkey}${timestamp}`).toString('base64');
    const maskedPhone = phoneNumber.length >= 7 ? `${phoneNumber.slice(0, 4)}***${phoneNumber.slice(-3)}` : phoneNumber;
    this.logger.log(`Initiating STK Push to ${maskedPhone} for KES ${amount} (Ref: ${accountReference})`);

    const response = await fetch(`${this.baseUrl}/mpesa/stkpush/v1/processrequest`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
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
    });
    const data = (await response.json().catch(() => ({}))) as Record<string, unknown>;
    if (!response.ok || typeof data.CheckoutRequestID !== 'string' || typeof data.MerchantRequestID !== 'string') {
      this.logger.warn(`Daraja STK initiation failed with HTTP ${response.status}: ${JSON.stringify(data)}`);
      throw new ServiceUnavailableException('M-Pesa could not start the payment request.');
    }
    this.logger.log(`STK Push dispatched successfully. CheckoutRequestID: ${data.CheckoutRequestID}`);
    return {
      merchantRequestId: data.MerchantRequestID,
      checkoutRequestId: data.CheckoutRequestID,
      responseDescription: typeof data.ResponseDescription === 'string' ? data.ResponseDescription : 'STK Push sent.',
    };
  }

  async queryStkPush(checkoutRequestId: string): Promise<DarajaQueryResult> {
    const token = await this.accessToken();
    const timestamp = this.timestamp();
    const password = Buffer.from(`${this.shortcode}${this.passkey}${timestamp}`).toString('base64');
    const response = await fetch(`${this.baseUrl}/mpesa/stkpushquery/v1/query`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
      body: JSON.stringify({
        BusinessShortCode: this.shortcode,
        Password: password,
        Timestamp: timestamp,
        CheckoutRequestID: checkoutRequestId,
      }),
      signal: AbortSignal.timeout(15000),
    });
    const data = (await response.json().catch(() => ({}))) as Record<string, unknown>;

    // Safaricom returns HTTP 500 or error when transaction is still processing by user
    const errorCode = String(data.errorCode ?? '');
    const errorMessage = String(data.errorMessage ?? '');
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

    if (data.ResultCode !== undefined && data.ResultCode !== null) {
      const code = Number(data.ResultCode);
      const desc =
        typeof data.ResultDesc === 'string' && data.ResultDesc.length > 0
          ? data.ResultDesc
          : mapResultCodeToDescription(code);
      return {
        isPending: false,
        resultCode: code,
        resultDescription: desc,
      };
    }

    if (!response.ok) {
      this.logger.warn(`Daraja query returned HTTP ${response.status}: ${JSON.stringify(data)}`);
      throw new ServiceUnavailableException('M-Pesa status could not be reconciled.');
    }

    return {
      isPending: false,
      resultCode: 0,
      resultDescription: typeof data.ResultDesc === 'string' ? data.ResultDesc : 'M-Pesa status received.',
    };
  }
}
