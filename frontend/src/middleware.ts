import { defineMiddleware, sequence } from "astro:middleware";
import { wwwRedirectTarget } from "./lib/www-redirect";

/**
 * www.ryanriegel.com → https://ryanriegel.com (301), preserving path+query.
 *
 * blog-web is registered with kamal-proxy for BOTH hosts (deploy-web.yml
 * proxy.hosts) and the zone is DNS-only (grey cloud), so nothing else
 * performs this redirect. Apex requests fall straight through.
 *
 * The redirect target is always https:// + apex: TLS terminates at
 * kamal-proxy, and the canonical origin is the apex over TLS.
 */
const redirectToApex = defineMiddleware((context, next) => {
  const host = context.request.headers.get("host");
  const target = wwwRedirectTarget(host, context.url.pathname, context.url.search);
  if (target) return context.redirect(target, 301);
  return next();
});

export const onRequest = sequence(redirectToApex);
