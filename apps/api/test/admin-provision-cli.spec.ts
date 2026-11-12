import { describe, expect, it } from 'vitest';
import { validateStrongPassword } from '../src/admin/cli/provision-admin.js';

describe('Admin CLI Provisioning - Password Policy', () => {
  it('rejects passwords shorter than 12 characters', () => {
    expect(validateStrongPassword('Ab1!short')).toBe(
      'Password must be at least 12 characters long.',
    );
  });

  it('rejects passwords without uppercase letters', () => {
    expect(validateStrongPassword('adminpassword123!')).toBe(
      'Password must include at least one uppercase letter.',
    );
  });

  it('rejects passwords without lowercase letters', () => {
    expect(validateStrongPassword('ADMINPASSWORD123!')).toBe(
      'Password must include at least one lowercase letter.',
    );
  });

  it('rejects passwords without digits', () => {
    expect(validateStrongPassword('AdminPasswordSpecial!')).toBe(
      'Password must include at least one digit.',
    );
  });

  it('rejects passwords without special characters', () => {
    expect(validateStrongPassword('AdminPassword12345')).toBe(
      'Password must include at least one special character.',
    );
  });

  it('accepts compliant strong passwords', () => {
    expect(validateStrongPassword('OkoaAdmin@2026Safe!')).toBeNull();
  });
});
