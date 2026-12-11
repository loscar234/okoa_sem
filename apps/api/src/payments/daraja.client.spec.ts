import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import {
  BadRequestException,
  ServiceUnavailableException,
} from '@nestjs/common';
import { DarajaClient } from './daraja.client.js';

function jsonResponse(data: Record<string, unknown>, ok = true, status = 200) {
  return {
    ok,
    status,
    json: vi.fn().mockResolvedValue(data),
    text: vi.fn().mockResolvedValue(''),
  };
}

describe('DarajaClient', () => {
  let fetchMock: ReturnType<typeof vi.fn>;

  beforeEach(() => {
    vi.stubEnv('DARAJA_BASE_URL', 'https://sandbox.safaricom.co.ke');
    vi.stubEnv('DARAJA_CONSUMER_KEY', 'test-key');
    vi.stubEnv('DARAJA_CONSUMER_SECRET', 'test-secret');
    vi.stubEnv('DARAJA_SHORTCODE', '123456');
    vi.stubEnv('DARAJA_PASSKEY', 'test-passkey');
    vi.stubEnv(
      'DARAJA_CALLBACK_URL',
      'https://example.test/payments/daraja/callback',
    );
    fetchMock = vi.fn();
    vi.stubGlobal('fetch', fetchMock);
  });

  afterEach(() => {
    vi.unstubAllEnvs();
    vi.unstubAllGlobals();
    vi.restoreAllMocks();
  });

  it('sends an STK Push with exactly KES 20', async () => {
    fetchMock
      .mockResolvedValueOnce(
        jsonResponse({ access_token: 'test-token', expires_in: '3599' }),
      )
      .mockResolvedValueOnce(
        jsonResponse({
          CheckoutRequestID: 'checkout-123',
          MerchantRequestID: 'merchant-123',
          ResponseDescription: 'Accepted.',
        }),
      );
    const client = new DarajaClient();

    await client.initiateStkPush('254712345678', 20, 'OKOA-reference');

    const request = fetchMock.mock.calls[1][1];
    expect(JSON.parse(request.body).Amount).toBe(20);
    expect(request.method).toBe('POST');
  });

  it('refuses to dispatch an STK Push for any non-KES 20 amount', async () => {
    const client = new DarajaClient();

    await expect(
      client.initiateStkPush('254712345678', 19, 'OKOA-reference'),
    ).rejects.toBeInstanceOf(BadRequestException);
    expdoect(fetchMock).not.toHaveBeenCalled();
  });

  it('queries the stored checkout ID and accepts the standard response without callback metadata', async () => {
    fetchMock
      .mockResolvedValueOnce(
        jsonResponse({ access_token: 'test-token', expires_in: '3599' }),
      )
      .mockResolvedValueOnce(
        jsonResponse({
          ResponseCode: '0',
          MerchantRequestID: 'merchant-123',
          CheckoutRequestID: 'checkout-123',
          ResultCode: '0',
          ResultDesc: 'Success.',
        }),
      );
    const client = new DarajaClient();

    const result = await client.queryStkPush('checkout-123');

    expect(fetchMock.mock.calls[1][0]).toBe(
      'https://sandbox.safaricom.co.ke/mpesa/stkpushquery/v1/query',
    );
    expect(JSON.parse(fetchMock.mock.calls[1][1].body)).toMatchObject({
      CheckoutRequestID: 'checkout-123',
      BusinessShortCode: '123456',
    });
    expect(result).toMatchObject({
      isPending: false,
      resultCode: 0,
      merchantRequestId: 'merchant-123',
      checkoutRequestId: 'checkout-123',
    });
    expect(result.amount).toBeUndefined();
    expect(result.phoneNumber).toBeUndefined();
    expect(result.receiptNumber).toBeUndefined();
  });

  it('does not interpret an incomplete query response as successful', async () => {
    fetchMock
      .mockResolvedValueOnce(
        jsonResponse({ access_token: 'test-token', expires_in: '3599' }),
      )
      .mockResolvedValueOnce(
        jsonResponse({
          ResponseCode: '0',
          ResultCode: null,
          ResultDesc: 'Accepted.',
          CheckoutRequestID: 'checkout-123',
          MerchantRequestID: 'merchant-123',
          Amount: 20,
        }),
      );
    const client = new DarajaClient();

    await expect(client.queryStkPush('checkout-123')).rejects.toBeInstanceOf(
      ServiceUnavailableException,
    );
  });

  it('returns pending for Daraja processing responses without changing status', async () => {
    fetchMock
      .mockResolvedValueOnce(
        jsonResponse({ access_token: 'test-token', expires_in: '3599' }),
      )
      .mockResolvedValueOnce(
        jsonResponse(
          {
            errorCode: '500.001.1001',
            errorMessage: 'The transaction is being processed.',
          },
          false,
          500,
        ),
      );
    const client = new DarajaClient();

    const result = await client.queryStkPush('checkout-123');

    expect(result.isPending).toBe(true);
    expect(result.resultCode).toBe(-1);
  });

  it('rejects STK initiation with empty CheckoutRequestID', async () => {
    fetchMock
      .mockResolvedValueOnce(
        jsonResponse({ access_token: 'test-token', expires_in: '3599' }),
      )
      .mockResolvedValueOnce(
        jsonResponse({
          CheckoutRequestID: '',
          MerchantRequestID: 'merchant-123',
          ResponseDescription: 'Accepted.',
        }),
      );

    const client = new DarajaClient();

    await expect(
      client.initiateStkPush('254712345678', 20, 'OKOA-reference'),
    ).rejects.toBeInstanceOf(ServiceUnavailableException);
  });

  it('rejects STK initiation with missing CheckoutRequestID', async () => {
    fetchMock
      .mockResolvedValueOnce(
        jsonResponse({ access_token: 'test-token', expires_in: '3599' }),
      )
      .mockResolvedValueOnce(
        jsonResponse({
          MerchantRequestID: 'merchant-123',
          ResponseDescription: 'Accepted.',
        }),
      );

    const client = new DarajaClient();

    await expect(
      client.initiateStkPush('254712345678', 20, 'OKOA-reference'),
    ).rejects.toBeInstanceOf(ServiceUnavailableException);
  });

  it('rejects STK initiation with empty MerchantRequestID', async () => {
    fetchMock
      .mockResolvedValueOnce(
        jsonResponse({ access_token: 'test-token', expires_in: '3599' }),
      )
      .mockResolvedValueOnce(
        jsonResponse({
          CheckoutRequestID: 'checkout-123',
          MerchantRequestID: '',
          ResponseDescription: 'Accepted.',
        }),
      );

    const client = new DarajaClient();

    await expect(
      client.initiateStkPush('254712345678', 20, 'OKOA-reference'),
    ).rejects.toBeInstanceOf(ServiceUnavailableException);
  });

  it('rejects STK initiation with missing MerchantRequestID', async () => {
    fetchMock
      .mockResolvedValueOnce(
        jsonResponse({ access_token: 'test-token', expires_in: '3599' }),
      )
      .mockResolvedValueOnce(
        jsonResponse({
          CheckoutRequestID: 'checkout-123',
          ResponseDescription: 'Accepted.',
        }),
      );

    const client = new DarajaClient();

    await expect(
      client.initiateStkPush('254712345678', 20, 'OKOA-reference'),
    ).rejects.toBeInstanceOf(ServiceUnavailableException);
  });

  it.each([
    ['CheckoutRequestID', '   ', 'merchant-123'],
    ['MerchantRequestID', 'checkout-123', '   '],
    ['CheckoutRequestID', 123, 'merchant-123'],
    ['MerchantRequestID', 'checkout-123', 123],
  ])(
    'rejects malformed STK %s values',
    async (_label, checkoutId, merchantId) => {
      fetchMock
        .mockResolvedValueOnce(
          jsonResponse({ access_token: 'test-token', expires_in: '3599' }),
        )
        .mockResolvedValueOnce(
          jsonResponse({
            CheckoutRequestID: checkoutId,
            MerchantRequestID: merchantId,
            ResponseDescription: 'Accepted.',
          }),
        );

      const client = new DarajaClient();

      await expect(
        client.initiateStkPush('254712345678', 20, 'OKOA-reference'),
      ).rejects.toBeInstanceOf(ServiceUnavailableException);
    },
  );
});
