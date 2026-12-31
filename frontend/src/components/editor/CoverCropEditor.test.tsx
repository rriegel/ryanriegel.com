import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import { render, screen, cleanup, fireEvent } from '@testing-library/react';
import { createElement } from 'react';
import CoverCropEditor from './CoverCropEditor';
import { centerCrop, type CoverCrop } from '../../lib/cover-crop';

const IMAGE_SIZE = { width: 1600, height: 900 }; // 16:9
const STAGE_WIDTH = 640;

function renderEditor(overrides: Partial<Parameters<typeof CoverCropEditor>[0]> = {}) {
  const props = {
    src: '/rails/active_storage/blobs/redirect/x/cover.jpg',
    crop: null as CoverCrop | null,
    onChange: vi.fn(),
    ...overrides,
  };
  const utils = render(createElement(CoverCropEditor, props));
  return { ...utils, props };
}

function loadImage(size: { width: number; height: number } = IMAGE_SIZE) {
  const img = screen.getByTestId('cover-crop-image') as HTMLImageElement;
  Object.defineProperty(img, 'naturalWidth', { configurable: true, value: size.width });
  Object.defineProperty(img, 'naturalHeight', { configurable: true, value: size.height });
  fireEvent.load(img);
  return img;
}

function mockStageWidth() {
  const stage = screen.getByRole('group', { name: 'Cover crop area' });
  vi.spyOn(stage, 'getBoundingClientRect').mockReturnValue({
    width: STAGE_WIDTH,
    height: STAGE_WIDTH / (IMAGE_SIZE.width / IMAGE_SIZE.height),
    top: 0,
    left: 0,
    right: STAGE_WIDTH,
    bottom: 0,
    x: 0,
    y: 0,
    toJSON: () => ({}),
  } as DOMRect);
  return stage;
}

function windowCrop() {
  const win = screen.getByTestId('cover-crop-window');
  const num = (name: string) => Number(win.getAttribute(name));
  return { x: num('data-crop-x'), y: num('data-crop-y'), w: num('data-crop-w') };
}

describe('CoverCropEditor', () => {
  beforeEach(() => {
    cleanup();
  });

  afterEach(() => {
    vi.restoreAllMocks();
  });

  it('shows the default centre 4:1 crop without emitting on load', () => {
    const { props } = renderEditor();

    expect(screen.queryByTestId('cover-crop-window')).not.toBeInTheDocument();
    loadImage();

    const crop = windowCrop();
    expect(crop.w).toBe(1);
    expect(crop.x).toBe(0);
    expect(crop.y).toBeCloseTo(0.15625, 9);
    expect(props.onChange).not.toHaveBeenCalled();
  });

  it('renders the stored crop instead of the centre default', () => {
    renderEditor({ crop: { x: 0.1, y: 0.2, w: 0.5 } });
    loadImage();

    expect(windowCrop()).toEqual({ x: 0.1, y: 0.2, w: 0.5 });
  });

  it('renders the crop window with percentage geometry matching the stage', () => {
    renderEditor();
    loadImage();

    const win = screen.getByTestId('cover-crop-window');
    const ratio = IMAGE_SIZE.width / IMAGE_SIZE.height;
    expect(win.style.left).toBe('0%');
    expect(win.style.width).toBe('100%');
    expect(parseFloat(win.style.top)).toBeCloseTo(0.15625 * ratio * 100, 6);
    expect(parseFloat(win.style.height)).toBeCloseTo(0.25 * ratio * 100, 6);
  });

  it('drags the crop window with pointer movement', () => {
    const { props } = renderEditor();
    loadImage();
    const stage = mockStageWidth();

    fireEvent.pointerDown(stage, { pointerId: 1, clientX: 100, clientY: 100 });
    fireEvent.pointerMove(stage, { pointerId: 1, clientX: 100, clientY: 164 });

    expect(props.onChange).toHaveBeenCalledTimes(1);
    expect(props.onChange).toHaveBeenCalledWith({ x: 0, y: 0.25625, w: 1 });
    expect(windowCrop().y).toBeCloseTo(0.25625, 9);
  });

  it('clamps a drag at the image edges', () => {
    const { props } = renderEditor({ crop: { x: 0.25, y: 0.25, w: 0.5 } });
    loadImage();
    const stage = mockStageWidth();

    fireEvent.pointerDown(stage, { pointerId: 1, clientX: 300, clientY: 300 });
    fireEvent.pointerMove(stage, { pointerId: 1, clientX: 9000, clientY: 9000 });

    expect(props.onChange).toHaveBeenLastCalledWith({ x: 0.5, y: 0.4375, w: 0.5 });
    fireEvent.pointerUp(stage, { pointerId: 1, clientX: 9000, clientY: 9000 });
    fireEvent.pointerMove(stage, { pointerId: 1, clientX: 0, clientY: 0 });
    expect(props.onChange).toHaveBeenCalledTimes(1); // no movement after pointer up
  });

  it('zooms about the crop centre with the slider', () => {
    const { props } = renderEditor();
    loadImage();

    const slider = screen.getByLabelText('Zoom');
    fireEvent.change(slider, { target: { value: '2' } });

    expect(props.onChange).toHaveBeenCalledWith({ x: 0.25, y: 0.21875, w: 0.5 });
    const crop = windowCrop();
    expect(crop.w).toBe(0.5);
    expect(crop.x).toBe(0.25);
    expect(crop.y).toBeCloseTo(0.21875, 9);
  });

  it('zooms with the +/- buttons and clamps at the limits', () => {
    const { props } = renderEditor();
    loadImage();

    fireEvent.click(screen.getByRole('button', { name: 'Zoom in' }));
    expect(props.onChange).toHaveBeenLastCalledWith({ x: 0.1, y: 0.18125, w: 0.8 });

    fireEvent.click(screen.getByRole('button', { name: 'Zoom out' }));
    expect(props.onChange).toHaveBeenLastCalledWith({ x: 0, y: 0.15625, w: 1 });

    fireEvent.click(screen.getByRole('button', { name: 'Zoom out' }));
    expect(props.onChange).toHaveBeenLastCalledWith({ x: 0, y: 0.15625, w: 1 }); // clamped

    for (let i = 0; i < 20; i += 1) {
      fireEvent.click(screen.getByRole('button', { name: 'Zoom in' }));
    }
    expect(windowCrop().w).toBe(0.25); // 4x max zoom
  });

  it('Fit returns to the cover-fit zoom about the crop centre', () => {
    const { props } = renderEditor({ crop: { x: 0.25, y: 0.25, w: 0.5 } });
    loadImage();

    fireEvent.click(screen.getByRole('button', { name: 'Fit' }));

    expect(props.onChange).toHaveBeenCalledWith({ x: 0, y: 0.1875, w: 1 });
  });

  it('Reset returns to the centre crop', () => {
    const { props } = renderEditor({ crop: { x: 0.25, y: 0.25, w: 0.5 } });
    loadImage();

    fireEvent.click(screen.getByRole('button', { name: 'Reset' }));

    expect(props.onChange).toHaveBeenCalledWith(centerCrop(IMAGE_SIZE));
    expect(windowCrop().w).toBe(1);
    expect(windowCrop().x).toBe(0);
  });

  it('pans and zooms with the keyboard', () => {
    const { props } = renderEditor({ crop: { x: 0.25, y: 0.25, w: 0.5 } });
    loadImage();
    mockStageWidth();
    const stage = screen.getByRole('group', { name: 'Cover crop area' });

    fireEvent.keyDown(stage, { key: 'ArrowRight' });
    expect(props.onChange).toHaveBeenLastCalledWith({ x: 0.265625, y: 0.25, w: 0.5 });

    fireEvent.keyDown(stage, { key: '+' });
    expect(windowCrop().w).toBeCloseTo(1 / 2.25, 9);

    fireEvent.keyDown(stage, { key: '0' });
    expect(windowCrop()).toEqual({ x: 0, y: 0.15625, w: 1 });
  });

  it('shows an error and reports it when the image fails to load', () => {
    const onError = vi.fn();
    renderEditor({ onError });

    fireEvent.error(screen.getByTestId('cover-crop-image'));

    expect(screen.getByRole('alert')).toHaveTextContent(
      'Could not load cover image for cropping.'
    );
    expect(onError).toHaveBeenCalledWith('Could not load cover image for cropping.');
    expect(screen.queryByRole('group', { name: 'Cover crop area' })).not.toBeInTheDocument();
  });

  it('treats a zero natural size as a load failure', () => {
    const onError = vi.fn();
    renderEditor({ onError });

    loadImage({ width: 0, height: 0 });

    expect(onError).toHaveBeenCalled();
    expect(screen.getByRole('alert')).toBeInTheDocument();
  });
});
