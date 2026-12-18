const APEX = "ryanriegel.com";

/**
 * www → apex redirect target (pure, unit-testable).
 *
 * Returns the absolute apex URL to 301 to when the request arrived on the
 * www host, or null when no redirect is warranted (apex, or any other host).
 *
 * Why in-app: the zone is DNS-only (grey cloud) — see
 * vault Projects/ryanriegel-com-vps-deployment.md "no Cloudflare proxy".
 */
export function wwwRedirectTarget(
  hostHeader: string | null,
  pathname: string,
  search: string
): string | null {
  const hostname = (hostHeader ?? "").split(":")[0].trim().toLowerCase();
  if (hostname !== `www.${APEX}`) return null;
  return `https://${APEX}${pathname}${search}`;
}
