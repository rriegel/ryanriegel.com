import { describe, expect, it, vi, beforeEach } from 'vitest';
import { initFilterDropdowns } from './filter-dropdowns';

function renderFilters(selectedCategory = '') {
  document.body.innerHTML = `
    <div class="article-filters">
      <div class="filter-field">
        <div class="filter-dropdown" data-filter-dropdown data-filter-name="category">
          <button type="button" class="filter-button" aria-haspopup="listbox" aria-expanded="false">
            <span class="filter-value">All categories</span>
          </button>
          <ul class="filter-panel" role="listbox" hidden>
            <li role="option" class="filter-option" tabindex="-1" data-value="" aria-selected="${selectedCategory === ''}"><span>All categories</span></li>
            <li role="option" class="filter-option" tabindex="-1" data-value="tech" aria-selected="${selectedCategory === 'tech'}"><span>Tech</span></li>
            <li role="option" class="filter-option" tabindex="-1" data-value="devops" aria-selected="${selectedCategory === 'devops'}"><span>DevOps</span></li>
          </ul>
        </div>
      </div>
      <div class="filter-field">
        <div class="filter-dropdown" data-filter-dropdown data-filter-name="tag">
          <button type="button" class="filter-button" aria-haspopup="listbox" aria-expanded="false">
            <span class="filter-value">All tags</span>
          </button>
          <ul class="filter-panel" role="listbox" hidden>
            <li role="option" class="filter-option" tabindex="-1" data-value="" aria-selected="false"><span>All tags</span></li>
            <li role="option" class="filter-option" tabindex="-1" data-value="ruby" aria-selected="true"><span>Ruby</span></li>
          </ul>
        </div>
      </div>
    </div>
  `;
}

function setup(selectedCategory = '') {
  renderFilters(selectedCategory);
  const navigate = vi.fn();
  initFilterDropdowns(document, { navigate });
  const category = document.querySelector<HTMLElement>('[data-filter-name="category"]')!;
  const tag = document.querySelector<HTMLElement>('[data-filter-name="tag"]')!;
  const categoryButton = category.querySelector<HTMLButtonElement>('.filter-button')!;
  const categoryPanel = category.querySelector<HTMLElement>('.filter-panel')!;
  const tagButton = tag.querySelector<HTMLButtonElement>('.filter-button')!;
  const tagPanel = tag.querySelector<HTMLElement>('.filter-panel')!;
  return { navigate, category, tag, categoryButton, categoryPanel, tagButton, tagPanel };
}

describe('initFilterDropdowns', () => {
  beforeEach(() => {
    window.history.replaceState({}, '', '/articles');
  });

  it('opens the panel on button click and focuses the selected option', () => {
    const { categoryButton, categoryPanel } = setup('tech');

    categoryButton.click();

    expect(categoryPanel.hidden).toBe(false);
    expect(categoryButton.getAttribute('aria-expanded')).toBe('true');
    expect(document.activeElement).toBe(
      categoryPanel.querySelector('[data-value="tech"]')
    );

    categoryButton.click();
    expect(categoryPanel.hidden).toBe(true);
    expect(categoryButton.getAttribute('aria-expanded')).toBe('false');
  });

  it('navigates with the chosen category and keeps the other filter', () => {
    window.history.replaceState({}, '', '/articles?tag=ruby');
    const { navigate, categoryPanel } = setup();

    categoryPanel.querySelector<HTMLElement>('[data-value="tech"]')!.click();

    expect(navigate).toHaveBeenCalledWith('/articles?tag=ruby&category=tech');
  });

  it('clears a filter when choosing the "All" option', () => {
    window.history.replaceState({}, '', '/articles?category=tech&tag=ruby');
    const { navigate, categoryPanel } = setup('tech');

    categoryPanel.querySelector<HTMLElement>('[data-value=""]')!.click();

    expect(navigate).toHaveBeenCalledWith('/articles?tag=ruby');
  });

  it('opens one dropdown and closes the other', () => {
    const { categoryButton, categoryPanel, tagButton, tagPanel } = setup();

    tagButton.click();
    expect(tagPanel.hidden).toBe(false);
    expect(tagButton.getAttribute('aria-expanded')).toBe('true');

    categoryButton.click();
    expect(categoryPanel.hidden).toBe(false);
    expect(tagPanel.hidden).toBe(true);
    expect(tagButton.getAttribute('aria-expanded')).toBe('false');
  });

  it('supports arrow keys, Enter to select, and Escape to close', () => {
    const { navigate, categoryButton, categoryPanel } = setup('tech');

    categoryButton.dispatchEvent(new KeyboardEvent('keydown', { key: 'ArrowDown', bubbles: true }));
    expect(categoryPanel.hidden).toBe(false);
    expect(document.activeElement).toBe(
      categoryPanel.querySelector('[data-value="tech"]')
    );

    categoryPanel.dispatchEvent(new KeyboardEvent('keydown', { key: 'ArrowDown', bubbles: true }));
    expect(document.activeElement).toBe(
      categoryPanel.querySelector('[data-value="devops"]')
    );

    categoryPanel.dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', bubbles: true }));
    expect(navigate).toHaveBeenCalledWith('/articles?category=devops');
  });

  it('Escape closes the panel and returns focus to the button', () => {
    const { categoryButton, categoryPanel } = setup();

    categoryButton.click();
    categoryPanel.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', bubbles: true }));

    expect(categoryPanel.hidden).toBe(true);
    expect(document.activeElement).toBe(categoryButton);
  });

  it('closes an open panel on outside click', () => {
    const { categoryButton, categoryPanel } = setup();

    categoryButton.click();
    document.body.click();

    expect(categoryPanel.hidden).toBe(true);
    expect(categoryButton.getAttribute('aria-expanded')).toBe('false');
  });
});
