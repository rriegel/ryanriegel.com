import { describe, it, expect } from 'vitest';
import { resolvePageContent, ABOUT_FALLBACK } from './page-content';

describe('resolvePageContent', () => {
  it('falls back when the page is null', () => {
    expect(resolvePageContent(null)).toEqual(ABOUT_FALLBACK);
  });

  it('falls back when the page body is empty', () => {
    expect(resolvePageContent({ title: 'About', body: '' })).toEqual(ABOUT_FALLBACK);
  });

  it('uses the page content when present', () => {
    expect(resolvePageContent({ title: 'About Me', body: '<p>Hi</p>' })).toEqual({
      title: 'About Me',
      body: '<p>Hi</p>',
    });
  });

  it('falls back to the default title when the page title is blank', () => {
    expect(resolvePageContent({ title: '  ', body: '<p>Hi</p>' })).toEqual({
      title: 'About',
      body: '<p>Hi</p>',
    });
  });
});
