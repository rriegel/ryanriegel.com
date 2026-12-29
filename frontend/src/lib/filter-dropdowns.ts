import { buildFilterUrl } from './article-filters';

export interface FilterDropdownOptions {
  /** Override navigation (tests); defaults to a full page navigation. */
  navigate?: (url: string) => void;
}

/**
 * Wires up the custom category/tag filter dropdowns on /articles.
 *
 * Pattern: button (aria-haspopup="listbox", aria-expanded) + listbox panel
 * of role="option" items. Keyboard: ArrowDown/ArrowUp open and move, Home/End
 * jump, Enter/Space select, Escape closes and returns focus to the button,
 * Tab closes; click outside closes any open panel. Selecting an option
 * navigates immediately, preserving the other active filter.
 */
export function initFilterDropdowns(
  root: ParentNode = document,
  options: FilterDropdownOptions = {}
): void {
  const navigate =
    options.navigate ?? ((url: string) => window.location.assign(url));
  const dropdowns = Array.from(
    root.querySelectorAll<HTMLElement>('[data-filter-dropdown]')
  );

  function setOpen(dropdown: HTMLElement, open: boolean) {
    const button = dropdown.querySelector<HTMLButtonElement>('.filter-button');
    const panel = dropdown.querySelector<HTMLElement>('.filter-panel');
    if (!button || !panel) return;
    button.setAttribute('aria-expanded', String(open));
    panel.hidden = !open;
  }

  function closeAll(except?: HTMLElement | null) {
    for (const dropdown of dropdowns) {
      if (dropdown !== except) setOpen(dropdown, false);
    }
  }

  function optionsOf(dropdown: HTMLElement): HTMLElement[] {
    return Array.from(
      dropdown.querySelectorAll<HTMLElement>('[role="option"]')
    );
  }

  function selectedOption(dropdown: HTMLElement): HTMLElement | undefined {
    const options = optionsOf(dropdown);
    return (
      options.find(
        (option) => option.getAttribute('aria-selected') === 'true'
      ) ?? options[0]
    );
  }

  function choose(dropdown: HTMLElement, option: HTMLElement) {
    const name = dropdown.dataset.filterName;
    if (!name) return;
    const value = option.dataset.value ?? '';
    navigate(buildFilterUrl(window.location.search, { [name]: value }));
  }

  for (const dropdown of dropdowns) {
    const button = dropdown.querySelector<HTMLButtonElement>('.filter-button');
    const panel = dropdown.querySelector<HTMLElement>('.filter-panel');
    if (!button || !panel) continue;

    const open = (focus: 'selected' | 'last' = 'selected') => {
      closeAll(dropdown);
      setOpen(dropdown, true);
      const options = optionsOf(dropdown);
      const target =
        focus === 'last'
          ? options[options.length - 1]
          : selectedOption(dropdown);
      target?.focus();
    };

    button.addEventListener('click', () => {
      const isOpen = button.getAttribute('aria-expanded') === 'true';
      if (isOpen) {
        setOpen(dropdown, false);
        button.focus();
      } else {
        open();
      }
    });

    button.addEventListener('keydown', (event) => {
      if (event.key === 'ArrowDown' || event.key === 'ArrowUp') {
        event.preventDefault();
        open(event.key === 'ArrowDown' ? 'selected' : 'last');
      } else if (event.key === 'Escape') {
        setOpen(dropdown, false);
      }
    });

    panel.addEventListener('keydown', (event) => {
      const options = optionsOf(dropdown);
      const current = options.indexOf(document.activeElement as HTMLElement);

      switch (event.key) {
        case 'ArrowDown':
          event.preventDefault();
          options[(current + 1) % options.length]?.focus();
          break;
        case 'ArrowUp':
          event.preventDefault();
          options[(current - 1 + options.length) % options.length]?.focus();
          break;
        case 'Home':
          event.preventDefault();
          options[0]?.focus();
          break;
        case 'End':
          event.preventDefault();
          options[options.length - 1]?.focus();
          break;
        case 'Escape':
          event.preventDefault();
          setOpen(dropdown, false);
          button.focus();
          break;
        case 'Tab':
          setOpen(dropdown, false);
          break;
        case 'Enter':
        case ' ': {
          event.preventDefault();
          const active = document.activeElement as HTMLElement | null;
          if (active?.getAttribute('role') === 'option') {
            choose(dropdown, active);
          }
          break;
        }
      }
    });

    for (const option of optionsOf(dropdown)) {
      option.addEventListener('click', () => choose(dropdown, option));
    }
  }

  document.addEventListener('click', (event) => {
    const target = event.target as HTMLElement | null;
    if (!target?.closest('[data-filter-dropdown]')) closeAll();
  });
}
