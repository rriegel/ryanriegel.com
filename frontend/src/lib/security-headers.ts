/**
 * Security headers for every HTML/SSR response (blog-web).
 *
 * The Rails API gets Rails' own defaults (Rails sets HSTS,
 * X-Content-Type-Options, X-Frame-Options, Referrer-Policy on its responses),
 * but the Astro app sent none of these — verified against prod, where `/`,
 * `/admin` and 404s came back with only content-type/date/content-length.
 * That leaves /admin framable (clickjacking) and the whole site without HSTS
 * or sniffing protection.
 *
 * Notes on the values:
 *  - HSTS: mirrors the Rails API's `max-age=63072000; includeSubDomains`
 *    (config.force_ssl). No `preload` — that's a one-way door.
 *  - X-Frame-Options: DENY. Nothing on the site is meant to be framed; post
 *    bodies may EMBED third-party iframes, which this does not affect.
 *  - No Content-Security-Policy yet: Astro inlines scripts/styles (nav toggle,
 *    admin islands, theme tokens), so a CSP needs nonces/hashes — follow-up.
 */
export const SECURITY_HEADERS: Readonly<Record<string, string>> = {
  'Strict-Transport-Security': 'max-age=63072000; includeSubDomains',
  'X-Content-Type-Options': 'nosniff',
  'X-Frame-Options': 'DENY',
  'Referrer-Policy': 'strict-origin-when-cross-origin',
  'Permissions-Policy': 'camera=(), microphone=(), geolocation=()',
  'Cross-Origin-Opener-Policy': 'same-origin',
};

export function applySecurityHeaders(headers: Headers): void {
  for (const [name, value] of Object.entries(SECURITY_HEADERS)) {
    headers.set(name, value);
  }
}

/**
 * Attach security headers to a Response. Falls back to a copy when the
 * response's header guard is immutable (e.g. a Redirect response), which
 * would otherwise throw on `headers.set`.
 */
export function hardenResponse(response: Response): Response {
  try {
    applySecurityHeaders(response.headers);
    return response;
  } catch {
    const copy = new Response(response.body, response);
    applySecurityHeaders(copy.headers);
    return copy;
  }
}
