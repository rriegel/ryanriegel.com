/**
 * /blog → /articles redirect target (pure, unit-testable).
 *
 * The public article routes were renamed from /blog to /articles after the
 * site was live and the RSS feed had already published /blog/<slug> links.
 * Returns the new relative path (preserving the rest of the path and the
 * query string) to 301 to, or null when the path is not a legacy blog URL.
 *
 * Only "/blog" itself and "/blog/..." match — "/blogger" must not.
 */
export function legacyBlogRedirectTarget(
  pathname: string,
  search: string
): string | null {
  if (pathname === "/blog") {
    return `/articles${search}`;
  }
  if (pathname.startsWith("/blog/")) {
    return `/articles/${pathname.slice("/blog/".length)}${search}`;
  }
  return null;
}
