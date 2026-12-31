import { defineMiddleware, sequence } from "astro:middleware";
import { wwwRedirectTarget } from "./lib/www-redirect";
import {
  legacyBlogRedirectTarget,
  legacyTaxonomyRedirectTarget,
} from "./lib/legacy-redirect";
import { hardenResponse } from "./lib/security-headers";

/**
 * Response hardening for everything this app serves — pages, 404s, redirects
 * and raw responses (rss.xml). Wraps the rest of the chain so the headers land
 * on responses the other middlewares return too. See lib/security-headers.ts.
 */
const securityHeaders = defineMiddleware(async (_context, next) => {
  const response = await next();
  return hardenResponse(response);
});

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

/**
 * /blog → /articles (301), preserving path+query.
 *
 * The routes were renamed after the site was live, so old /blog/<slug>
 * links (and RSS items already in readers) must not 404. Runs after the
 * www redirect; astro pages themselves no longer exist under /blog.
 */
const redirectLegacyBlog = defineMiddleware((context, next) => {
  const target = legacyBlogRedirectTarget(
    context.url.pathname,
    context.url.search
  );
  if (target) return context.redirect(target, 301);
  return next();
});

/**
 * /articles/category/<slug> and /articles/tag/<slug> (301) → the combined
 * filter on /articles?category=<slug>&tag=<slug>. Those per-taxonomy routes
 * were removed once the articles index gained filters; old links still land.
 */
const redirectLegacyTaxonomy = defineMiddleware((context, next) => {
  const target = legacyTaxonomyRedirectTarget(
    context.url.pathname,
    context.url.search
  );
  if (target) return context.redirect(target, 301);
  return next();
});

export const onRequest = sequence(
  securityHeaders,
  redirectToApex,
  redirectLegacyBlog,
  redirectLegacyTaxonomy
);
