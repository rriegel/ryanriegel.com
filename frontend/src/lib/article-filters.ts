/**
 * Filter URL builder for the /articles index (pure, unit-testable).
 *
 * Applies a single filter change on top of the current query string, keeps
 * the other active filter, drops `page` (a changed filter starts at page 1),
 * and omits params for cleared filters ("All categories" / "All tags").
 */
export function buildFilterUrl(
  search: string,
  changes: Record<string, string>
): string {
  const params = new URLSearchParams(search);
  for (const [key, value] of Object.entries(changes)) {
    if (value) {
      params.set(key, value);
    } else {
      params.delete(key);
    }
  }
  params.delete('page');
  const query = params.toString();
  return query ? `/articles?${query}` : '/articles';
}
