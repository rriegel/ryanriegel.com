/**
 * Pure helpers for the public email-subscription pages (`/subscribe`).
 */

export interface StatusBanner {
  tone: 'success' | 'error';
  message: string;
}

export const SUBSCRIBE_SUCCESS_MESSAGE = 'Check your inbox to confirm your subscription.';

export function normalizeEmail(raw: unknown): string {
  return String(raw ?? '').trim().toLowerCase();
}

export function isValidEmail(email: string): boolean {
  return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email);
}

export function bannerForStatus(status: string | null): StatusBanner | null {
  switch (status) {
    case 'confirmed':
      return {
        tone: 'success',
        message: "You're subscribed — thanks! You'll get an email when a new post goes up.",
      };
    case 'unsubscribed':
      return {
        tone: 'success',
        message: "You've been unsubscribed and won't receive any more newsletter emails.",
      };
    case 'invalid':
      return {
        tone: 'error',
        message: 'That link is invalid or expired. Try subscribing again below.',
      };
    default:
      return null;
  }
}

export function subscribeFailureMessage(data: unknown): string {
  if (data && typeof data === 'object' && Array.isArray((data as { errors?: unknown }).errors)) {
    const errors = (data as { errors: unknown[] }).errors.filter(
      (error): error is string => typeof error === 'string'
    );
    if (errors.length > 0) {
      return errors.join(', ');
    }
  }
  return 'Something went wrong. Please try again.';
}
