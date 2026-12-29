import { describe, expect, it } from 'vitest';
import { buildFilterUrl } from './article-filters';

describe('buildFilterUrl', () => {
  it('sets a category on an unfiltered list', () => {
    expect(buildFilterUrl('', { category: 'tech' })).toBe('/articles?category=tech');
  });

  it('keeps the other active filter', () => {
    expect(buildFilterUrl('?category=tech', { tag: 'ruby' })).toBe(
      '/articles?category=tech&tag=ruby'
    );
    expect(buildFilterUrl('?tag=ruby', { category: 'tech' })).toBe(
      '/articles?tag=ruby&category=tech'
    );
  });

  it('replaces an existing value for the same filter', () => {
    expect(buildFilterUrl('?category=tech&tag=ruby', { category: 'devops' })).toBe(
      '/articles?category=devops&tag=ruby'
    );
  });

  it('removes the param when clearing a filter', () => {
    expect(buildFilterUrl('?category=tech&tag=ruby', { category: '' })).toBe(
      '/articles?tag=ruby'
    );
  });

  it('drops the page param when a filter changes', () => {
    expect(buildFilterUrl('?category=tech&page=3', { tag: 'ruby' })).toBe(
      '/articles?category=tech&tag=ruby'
    );
  });

  it('returns the bare index when nothing is left', () => {
    expect(buildFilterUrl('?category=tech', { category: '' })).toBe('/articles');
  });
});
