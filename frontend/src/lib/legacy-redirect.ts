/**
 * Legacy URL redirect targets (pure, unit-testable).
 *
 * Two families of pre-filter URLs are still in the wild and must 301 instead
 * of 404:
 *  - /blog/* — pre-rename article routes (the site was live and the RSS feed
 *    had already published /blog/<slug> links)
 *  - /articles/category/<slug> and /articles/tag/<slug> — superseded by the
 *    combined filter on /articles?category=<slug>&tag=<slug>
 *
 * Both funnel into the canonical shapes: /articles/<slug> for posts and
 * /articles?category=…&tag=… for taxonomy listings.
 */

function taxonomyParamTarget(
  kind: "category" | "tag",
  rawSlug: string,
  search: string
): string {
  // Decode via URLSearchParams so percent-encoded slugs are handled safely
  // and re-encoded exactly once by toString().
  const slug = new URLSearchParams(`slug=${rawSlug}`).get("slug") ?? rawSlug;
  const params = new URLSearchParams();
  params.set(kind, slug);
  // Keep unrelated params (e.g. ?page=3) so paginated legacy links land on
  // the same page of the filtered list.
  for (const [key, value] of new URLSearchParams(search)) {
    if (key !== kind) params.append(key, value);
  }
  return `/articles?${params.toString()}`;
}

export function legacyBlogRedirectTarget(
  pathname: string,
  search: string
): string | null {
  if (pathname === "/blog") {
    return `/articles${search}`;
  }
  if (!pathname.startsWith("/blog/")) {
    return null;
  }

  const rest = pathname.slice("/blog/".length);
  const taxonomy = /^(category|tag)\/([^/]+)\/?$/.exec(rest);
  if (taxonomy) {
    return taxonomyParamTarget(
      taxonomy[1] as "category" | "tag",
      taxonomy[2],
      search
    );
  }
  return `/articles/${rest}${search}`;
}

export function legacyTaxonomyRedirectTarget(
  pathname: string,
  search: string
): string | null {
  const match = /^\/articles\/(category|tag)\/([^/]+)\/?$/.exec(pathname);
  if (!match) return null;
  return taxonomyParamTarget(
    match[1] as "category" | "tag",
    match[2],
    search
  );
}
