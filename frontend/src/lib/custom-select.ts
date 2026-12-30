/**
 * Behavior for the custom listbox select (components/CustomSelect.astro),
 * the admin counterpart of the public /articles filter dropdowns
 * (lib/filter-dropdowns.ts).
 *
 * Pattern: button (aria-haspopup="listbox", aria-expanded) + listbox panel
 * of role="option" items backed by a hidden input that keeps the selected
 * value and fires a bubbling `change` event. Keyboard: ArrowDown/ArrowUp open
 * and move, Home/End jump, Enter/Space select, Escape closes and returns
 * focus to the button, Tab closes; click outside closes any open panel.
 */

export interface CustomSelectOption {
  value: string;
  label: string;
}

export interface CustomSelectInitOptions {
  /** Called after a selection is made (after the hidden input's change event). */
  onChange?: (value: string, root: HTMLElement) => void;
}

const SVG_NS = 'http://www.w3.org/2000/svg';

function createIcon(name: 'check' | 'chevron-down', className: string): SVGSVGElement {
  const svg = document.createElementNS(SVG_NS, 'svg');
  svg.setAttribute('class', className);
  svg.setAttribute('width', '14');
  svg.setAttribute('height', '14');
  svg.setAttribute('viewBox', '0 0 24 24');
  svg.setAttribute('fill', 'none');
  svg.setAttribute('stroke', 'currentColor');
  svg.setAttribute('stroke-width', '2');
  svg.setAttribute('stroke-linecap', 'round');
  svg.setAttribute('stroke-linejoin', 'round');
  svg.setAttribute('aria-hidden', 'true');
  svg.setAttribute('focusable', 'false');
  const path = document.createElementNS(SVG_NS, 'path');
  path.setAttribute('d', name === 'check' ? 'M20 6 9 17l-5-5' : 'm6 9 6 6 6-6');
  svg.appendChild(path);
  return svg;
}

function rootOf(target: HTMLElement): HTMLElement | null {
  return target.matches('[data-custom-select]')
    ? target
    : target.closest<HTMLElement>('[data-custom-select]');
}

function optionsOf(root: HTMLElement): HTMLElement[] {
  return Array.from(root.querySelectorAll<HTMLElement>('[role="option"]'));
}

export function setCustomSelectOptions(
  target: HTMLElement,
  options: CustomSelectOption[],
  selected?: string
): void {
  const root = rootOf(target);
  if (!root) return;
  const panel = root.querySelector<HTMLElement>('.custom-select-panel');
  const input = root.querySelector<HTMLInputElement>('.custom-select-input');
  const valueEl = root.querySelector<HTMLElement>('.custom-select-value');
  if (!panel || !input) return;

  const current = selected ?? input.value;
  panel.textContent = '';
  for (const option of options) {
    const li = document.createElement('li');
    li.className = 'custom-select-option';
    li.setAttribute('role', 'option');
    li.setAttribute('tabindex', '-1');
    li.dataset.value = option.value;
    li.setAttribute('aria-selected', String(option.value === current));
    const label = document.createElement('span');
    label.textContent = option.label;
    li.appendChild(label);
    li.appendChild(createIcon('check', 'check'));
    panel.appendChild(li);
  }

  const match = options.find((option) => option.value === current);
  input.value = match ? match.value : '';
  if (valueEl) valueEl.textContent = (match ?? options[0])?.label ?? '';
}

export function initCustomSelects(
  root: ParentNode = document,
  options: CustomSelectInitOptions = {}
): void {
  const selects = Array.from(
    root.querySelectorAll<HTMLElement>('[data-custom-select]')
  );

  function setOpen(select: HTMLElement, open: boolean) {
    const button = select.querySelector<HTMLButtonElement>('.custom-select-button');
    const panel = select.querySelector<HTMLElement>('.custom-select-panel');
    if (!button || !panel) return;
    button.setAttribute('aria-expanded', String(open));
    panel.hidden = !open;
  }

  function closeAll(except?: HTMLElement | null) {
    for (const select of selects) {
      if (select !== except) setOpen(select, false);
    }
  }

  function selectedOption(select: HTMLElement): HTMLElement | undefined {
    const options = optionsOf(select);
    return (
      options.find((option) => option.getAttribute('aria-selected') === 'true') ??
      options[0]
    );
  }

  function choose(select: HTMLElement, option: HTMLElement) {
    const input = select.querySelector<HTMLInputElement>('.custom-select-input');
    if (!input) return;
    const value = option.dataset.value ?? '';
    input.value = value;
    const valueEl = select.querySelector<HTMLElement>('.custom-select-value');
    if (valueEl) {
      valueEl.textContent = option.querySelector('span')?.textContent ?? option.textContent ?? '';
    }
    for (const opt of optionsOf(select)) {
      opt.setAttribute('aria-selected', String(opt === option));
    }
    setOpen(select, false);
    input.dispatchEvent(new Event('change', { bubbles: true }));
    options.onChange?.(value, select);
  }

  for (const select of selects) {
    const button = select.querySelector<HTMLButtonElement>('.custom-select-button');
    const panel = select.querySelector<HTMLElement>('.custom-select-panel');
    if (!button || !panel) continue;

    const open = (focus: 'selected' | 'last' = 'selected') => {
      closeAll(select);
      setOpen(select, true);
      const opts = optionsOf(select);
      const target = focus === 'last' ? opts[opts.length - 1] : selectedOption(select);
      target?.focus();
    };

    button.addEventListener('click', () => {
      const isOpen = button.getAttribute('aria-expanded') === 'true';
      if (isOpen) {
        setOpen(select, false);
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
        setOpen(select, false);
      }
    });

    // Delegated so options rebuilt by setCustomSelectOptions stay clickable.
    panel.addEventListener('click', (event) => {
      const target = event.target as HTMLElement | null;
      const option = target?.closest<HTMLElement>('[role="option"]');
      if (option && panel.contains(option)) choose(select, option);
    });

    panel.addEventListener('keydown', (event) => {
      const opts = optionsOf(select);
      const current = opts.indexOf(document.activeElement as HTMLElement);

      switch (event.key) {
        case 'ArrowDown':
          event.preventDefault();
          opts[(current + 1) % opts.length]?.focus();
          break;
        case 'ArrowUp':
          event.preventDefault();
          opts[(current - 1 + opts.length) % opts.length]?.focus();
          break;
        case 'Home':
          event.preventDefault();
          opts[0]?.focus();
          break;
        case 'End':
          event.preventDefault();
          opts[opts.length - 1]?.focus();
          break;
        case 'Escape':
          event.preventDefault();
          setOpen(select, false);
          button.focus();
          break;
        case 'Tab':
          setOpen(select, false);
          break;
        case 'Enter':
        case ' ': {
          event.preventDefault();
          const active = document.activeElement as HTMLElement | null;
          if (active?.getAttribute('role') === 'option') {
            choose(select, active);
          }
          break;
        }
      }
    });
  }

  document.addEventListener('click', (event) => {
    const target = event.target as HTMLElement | null;
    if (!target?.closest('[data-custom-select]')) closeAll();
  });
}
