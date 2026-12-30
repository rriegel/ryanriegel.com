import { describe, expect, it, vi } from 'vitest';
import { initCustomSelects, setCustomSelectOptions } from './custom-select';

function renderSelects() {
  document.body.innerHTML = `
    <div class="custom-select-field" data-custom-select data-select-id="category">
      <span class="custom-select-label" id="category-label">Category</span>
      <div class="custom-select">
        <button type="button" class="custom-select-button" aria-haspopup="listbox" aria-expanded="false" aria-labelledby="category-label category-value">
          <span class="custom-select-value" id="category-value">— None —</span>
        </button>
        <ul class="custom-select-panel" role="listbox" aria-labelledby="category-label" hidden>
          <li class="custom-select-option" role="option" tabindex="-1" data-value="" aria-selected="true"><span>— None —</span></li>
          <li class="custom-select-option" role="option" tabindex="-1" data-value="1" aria-selected="false"><span>Tech</span></li>
          <li class="custom-select-option" role="option" tabindex="-1" data-value="2" aria-selected="false"><span>DevOps</span></li>
        </ul>
      </div>
      <input type="hidden" class="custom-select-input" id="category" value="" />
    </div>
    <div class="custom-select-field" data-custom-select data-select-id="status">
      <span class="custom-select-label" id="status-label">Status</span>
      <div class="custom-select">
        <button type="button" class="custom-select-button" aria-haspopup="listbox" aria-expanded="false" aria-labelledby="status-label status-value">
          <span class="custom-select-value" id="status-value">Draft</span>
        </button>
        <ul class="custom-select-panel" role="listbox" aria-labelledby="status-label" hidden>
          <li class="custom-select-option" role="option" tabindex="-1" data-value="draft" aria-selected="true"><span>Draft</span></li>
          <li class="custom-select-option" role="option" tabindex="-1" data-value="published" aria-selected="false"><span>Published</span></li>
        </ul>
      </div>
      <input type="hidden" class="custom-select-input" id="status" value="draft" />
    </div>
  `;
}

function setup() {
  renderSelects();
  const onChange = vi.fn();
  initCustomSelects(document, { onChange });
  const category = document.querySelector<HTMLElement>('[data-select-id="category"]')!;
  const status = document.querySelector<HTMLElement>('[data-select-id="status"]')!;
  const categoryButton = category.querySelector<HTMLButtonElement>('.custom-select-button')!;
  const categoryPanel = category.querySelector<HTMLElement>('.custom-select-panel')!;
  const categoryInput = document.getElementById('category') as HTMLInputElement;
  const statusButton = status.querySelector<HTMLButtonElement>('.custom-select-button')!;
  const statusPanel = status.querySelector<HTMLElement>('.custom-select-panel')!;
  const statusInput = document.getElementById('status') as HTMLInputElement;
  return {
    onChange,
    category,
    status,
    categoryButton,
    categoryPanel,
    categoryInput,
    statusButton,
    statusPanel,
    statusInput,
  };
}

describe('initCustomSelects', () => {
  it('opens the panel on button click and focuses the selected option', () => {
    const { categoryButton, categoryPanel } = setup();

    categoryButton.click();
    expect(categoryPanel.hidden).toBe(false);
    expect(categoryButton.getAttribute('aria-expanded')).toBe('true');
    expect(document.activeElement).toBe(
      categoryPanel.querySelector('[role="option"][data-value=""]')
    );

    categoryButton.click();
    expect(categoryPanel.hidden).toBe(true);
    expect(categoryButton.getAttribute('aria-expanded')).toBe('false');
  });

  it('selects an option, updates the hidden input and label, and fires change', () => {
    const { onChange, categoryButton, categoryPanel, categoryInput } = setup();
    const changeListener = vi.fn();
    categoryInput.addEventListener('change', changeListener);

    // Click the inner span to exercise the delegated handler.
    categoryPanel.querySelector<HTMLElement>('[data-value="2"] span')!.click();

    expect(categoryInput.value).toBe('2');
    expect(document.getElementById('category-value')!.textContent).toBe('DevOps');
    expect(changeListener).toHaveBeenCalledTimes(1);
    expect(onChange).toHaveBeenCalledWith('2', expect.any(HTMLElement));
    expect(categoryPanel.hidden).toBe(true);
    expect(categoryButton.getAttribute('aria-expanded')).toBe('false');
    expect(
      categoryPanel.querySelector('[data-value="2"]')!.getAttribute('aria-selected')
    ).toBe('true');
    expect(
      categoryPanel.querySelector('[data-value=""]')!.getAttribute('aria-selected')
    ).toBe('false');
  });

  it('opens one dropdown and closes the other', () => {
    const { categoryButton, categoryPanel, statusButton, statusPanel } = setup();

    statusButton.click();
    expect(statusPanel.hidden).toBe(false);
    expect(statusButton.getAttribute('aria-expanded')).toBe('true');

    categoryButton.click();
    expect(categoryPanel.hidden).toBe(false);
    expect(statusPanel.hidden).toBe(true);
    expect(statusButton.getAttribute('aria-expanded')).toBe('false');
  });

  it('supports arrow keys, Enter to select, and Escape to close', () => {
    const { onChange, categoryButton, categoryPanel, categoryInput } = setup();

    categoryButton.dispatchEvent(new KeyboardEvent('keydown', { key: 'ArrowDown', bubbles: true }));
    expect(categoryPanel.hidden).toBe(false);
    expect(document.activeElement).toBe(
      categoryPanel.querySelector('[data-value=""]')
    );

    categoryPanel.dispatchEvent(new KeyboardEvent('keydown', { key: 'ArrowDown', bubbles: true }));
    expect(document.activeElement).toBe(
      categoryPanel.querySelector('[data-value="1"]')
    );

    categoryPanel.dispatchEvent(new KeyboardEvent('keydown', { key: 'ArrowDown', bubbles: true }));
    expect(document.activeElement).toBe(
      categoryPanel.querySelector('[data-value="2"]')
    );

    categoryPanel.dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', bubbles: true }));
    expect(categoryInput.value).toBe('2');
    expect(onChange).toHaveBeenCalledWith('2', expect.any(HTMLElement));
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

  it('setCustomSelectOptions rebuilds the options and keeps them selectable', () => {
    const { onChange, categoryPanel, categoryInput } = setup();

    setCustomSelectOptions(categoryInput, [
      { value: '', label: '— None —' },
      { value: '10', label: 'Cooking' },
      { value: '11', label: 'Travel' },
    ], '11');

    expect(categoryInput.value).toBe('11');
    expect(document.getElementById('category-value')!.textContent).toBe('Travel');
    expect(categoryPanel.querySelectorAll('[role="option"]')).toHaveLength(3);
    expect(
      categoryPanel.querySelector('[data-value="11"]')!.getAttribute('aria-selected')
    ).toBe('true');

    categoryPanel.querySelector<HTMLElement>('[data-value="10"]')!.click();
    expect(categoryInput.value).toBe('10');
    expect(onChange).toHaveBeenCalledWith('10', expect.any(HTMLElement));
  });

  it('setCustomSelectOptions falls back to the first option when no value matches', () => {
    const { categoryInput } = setup();

    setCustomSelectOptions(categoryInput, [
      { value: '', label: '— None —' },
      { value: '10', label: 'Cooking' },
    ], 'missing');

    expect(categoryInput.value).toBe('');
    expect(document.getElementById('category-value')!.textContent).toBe('— None —');
  });
});
