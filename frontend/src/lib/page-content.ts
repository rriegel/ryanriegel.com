export interface PageContent {
  title: string;
  body: string;
}

// Current static About copy — also the initial DB seed
// (db/migrate/20261230000001_seed_about_page.rb). The page must keep rendering
// even if the API is unreachable or the row is missing.
export const ABOUT_FALLBACK: PageContent = {
  title: 'About',
  body: `<p>This project was inspired by a few different things:</p>
<p>1. My growing disdain for the big social media apps</p>
<p>2. Wanting to recreate an old internet experience</p>
<p>3. Other nerdy reasons that I'll probably write posts about!</p>`,
};

export function resolvePageContent(
  page: { title?: string | null; body?: string | null } | null
): PageContent {
  if (!page || !page.body) return ABOUT_FALLBACK;
  return {
    title: page.title?.trim() || ABOUT_FALLBACK.title,
    body: page.body,
  };
}
