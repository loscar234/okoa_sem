import { Injectable, Logger, ServiceUnavailableException } from '@nestjs/common';

export interface DarajaStkResult {
  merchantRequestId: string;
  checkoutRequestId: string;
  responseDescription: string;
}

export interface DarajaQueryResult {
  resultCode: number;
  resultDescription: string;
  receiptNumber?: string;
}

@Injectable()
export class DarajaClient {
  private readonly logger = new Logger(DarajaClient.name);
  private readonly baseUrl = process.env.DARAJA_BASE_URL ?? 'https://sandbox.safaricom.co.ke';
  private readonly consumerKey = process.env.DARAJA_CONSUMER_KEY ?? '';
  private readonly consumerSecret = process.env.DARAJA_CONSUMER_SECRET ?? '';
  private readonly shortcode = process.env.DARAJA_SHORTCODE ?? '';
  private readonly passkey = process.env.DARAJA_PASSKEY ?? '';
  private readonly callbackUrl = process.env.DARAJA_CALLBACK_URL ?? '';

  private requireConfig(): void {
    if (!this.consumerKey || !this.consumerSecret || !this.shortcode || !this.passkey || !this.callbackUrl) {
      throw new ServiceUnavailableException('M-Pesa payment service is not configured.');
    }
  }

  private timestamp(): string {
    const now = new Date();
    const parts = [now.getFullYear(), now.getMonth() + 1, now.getDate(), now.getHours(), now.getMinutes(), now.getSeconds()]
      .map((value) => value.toString().padStart(2, '0'));
    return parts.join('');
  }

  private async accessToken(): Promise<string> {
    this.requireConfig();
    const credentials = Buffer.from(`${this.consumerKey}:${this.consumerSecret}`).toString('base64');
    const response = await fetch(`${this.baseUrl}/oauth/v1/generate?grant_type=client_credentials`, {
      headers: { Authorization: `Basic ${credentials}` },
      signal: AbortSignal.timeout(10000),
    });
    if (!response.ok) throw new ServiceUnavailableException('M-Pesa authentication failed.');
    const data = (await response.json()) as { access_token?: string };
    if (!data.access_token) throw new ServiceUnavailableException('M-Pesa authentication response was invalid.');
    return data.access_token;
  }

  async initiateStkPush(phoneNumber: string, amount: number, accountReference: string): Promise<DarajaStkResult> {
    const token = await this.accessToken();
    const timestamp = this.timestamp();
    const password = Buffer.from(`${this.shortcode}${this.passkey}${timestamp}`).toString('base64');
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
      this.logger.warn(`Daraja STK initiation failed with HTTP ${response.status}`);
      throw new ServiceUnavailableException('M-Pesa could not start the payment request.');
    }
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
      body: JSON.stringify({ BusinessShortCode: this.shortcode, Password: password, Timestamp: timestamp, CheckoutRequestID: checkoutRequestId }),
      signal: AbortSignal.timeout(15000),
    });
    const data = (await response.json().catch(() => ({}))) as Record<string, unknown>;
    if (!response.ok || typeof data.ResultCode !== 'string' && typeof data.ResultCode !== 'number') {
      throw new ServiceUnavailableException('M-Pesa status could not be reconciled.');
    }
    return {
      resultCode: Number(data.ResultCode),
      resultDescription: typeof data.ResultDesc === 'string' ? data.ResultDesc : 'M-Pesa status received.',
    };
  }
}
