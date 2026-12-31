import { describe, it, expect } from 'vitest';
import {
  normalizeEmail,
  isValidEmail,
  bannerForStatus,
  subscribeFailureMessage,
} from './subscribe';

describe('normalizeEmail', () => {
  it('trims and downcases', () => {
    expect(normalizeEmail('  Reader@Example.COM ')).toBe('reader@example.com');
  });

  it('handles null/undefined', () => {
    expect(normalizeEmail(null)).toBe('');
    expect(normalizeEmail(undefined)).toBe('');
  });
});

describe('isValidEmail', () => {
  it('accepts a normal address', () => {
    expect(isValidEmail('reader@example.com')).toBe(true);
  });

  it('rejects malformed addresses', () => {
    expect(isValidEmail('')).toBe(false);
    expect(isValidEmail('not-an-email')).toBe(false);
    expect(isValidEmail('reader@example')).toBe(false);
    expect(isValidEmail('reader @example.com')).toBe(false);
  });
});

describe('bannerForStatus', () => {
  it('maps confirmed to a success banner', () => {
    expect(bannerForStatus('confirmed')).toMatchObject({ tone: 'success' });
  });

  it('maps unsubscribed to a success banner', () => {
    expect(bannerForStatus('unsubscribed')).toMatchObject({ tone: 'success' });
  });

  it('maps invalid to an error banner', () => {
    expect(bannerForStatus('invalid')).toMatchObject({ tone: 'error' });
  });

  it('returns null for unknown or missing statuses', () => {
    expect(bannerForStatus(null)).toBeNull();
    expect(bannerForStatus('whatever')).toBeNull();
  });
});

describe('subscribeFailureMessage', () => {
  it('joins error strings from the API response', () => {
    expect(subscribeFailureMessage({ errors: ['Email has already been taken', 'Other'] })).toBe(
      'Email has already been taken, Other'
    );
  });

  it('falls back for missing or non-array errors', () => {
    expect(subscribeFailureMessage(null)).toBe('Something went wrong. Please try again.');
    expect(subscribeFailureMessage({ errors: 'nope' })).toBe('Something went wrong. Please try again.');
    expect(subscribeFailureMessage({ errors: [] })).toBe('Something went wrong. Please try again.');
  });
});
