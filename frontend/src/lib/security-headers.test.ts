import { describe, it, expect } from 'vitest';
import { SECURITY_HEADERS, applySecurityHeaders, hardenResponse } from './security-headers';

describe('security headers', () => {
  it('defines the baseline hardening set', () => {
    expect(SECURITY_HEADERS['Strict-Transport-Security']).toBe(
      'max-age=63072000; includeSubDomains'
    );
    expect(SECURITY_HEADERS['X-Content-Type-Options']).toBe('nosniff');
    expect(SECURITY_HEADERS['X-Frame-Options']).toBe('DENY');
    expect(SECURITY_HEADERS['Referrer-Policy']).toBe('strict-origin-when-cross-origin');
    expect(SECURITY_HEADERS['Permissions-Policy']).toContain('camera=()');
  });

  it('applies every header without clobbering existing ones', () => {
    const headers = new Headers({ 'Content-Type': 'text/html' });

    applySecurityHeaders(headers);

    expect(headers.get('Content-Type')).toBe('text/html');
    for (const [name, value] of Object.entries(SECURITY_HEADERS)) {
      expect(headers.get(name)).toBe(value);
    }
  });

  it('hardens a normal response in place', () => {
    const response = new Response('<html></html>', {
      status: 200,
      headers: { 'Content-Type': 'text/html' },
    });

    const result = hardenResponse(response);

    expect(result).toBe(response);
    expect(result.headers.get('X-Frame-Options')).toBe('DENY');
    expect(result.headers.get('Content-Type')).toBe('text/html');
  });

  it('copies a response whose headers are immutable', () => {
    const redirected = Response.redirect('https://ryanriegel.com/', 301);

    const result = hardenResponse(redirected);

    expect(result.status).toBe(301);
    expect(result.headers.get('Location')).toBe('https://ryanriegel.com/');
    expect(result.headers.get('X-Content-Type-Options')).toBe('nosniff');
  });
});
