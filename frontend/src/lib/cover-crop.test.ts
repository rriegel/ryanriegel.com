import { describe, it, expect } from 'vitest';
import {
  COVER_ASPECT,
  centerCrop,
  clampCrop,
  cropPixelRect,
  cropZoom,
  displayDimensions,
  fractionHeight,
  isValidCrop,
  maxCropWidth,
  minCropWidth,
  outputCrop,
  panCrop,
  zoomCrop,
  type CoverCrop,
  type ImageSize,
} from './cover-crop';

const landscape: ImageSize = { width: 4000, height: 3000 };
const wide: ImageSize = { width: 8000, height: 1000 };
const portrait: ImageSize = { width: 1200, height: 2000 };
const square: ImageSize = { width: 1200, height: 1200 };

function crop(_size: ImageSize, x: number, y: number, w: number): CoverCrop {
  return { x, y, w };
}

describe('cover-crop math (mirrors CoverCrop Ruby PORO)', () => {
  describe('centerCrop', () => {
    it('uses full width and a centred band for a 16:9 image', () => {
      const c = centerCrop({ width: 1600, height: 900 });
      expect(c.w).toBe(1);
      expect(c.x).toBe(0);
      expect(c.y).toBeCloseTo(0.15625, 9);
    });

    it('uses full width and a centred band for a 4:3 image', () => {
      const c = centerCrop(landscape);
      expect(c.w).toBe(1);
      expect(c.x).toBe(0);
      expect(c.y).toBeCloseTo((0.75 - 0.25) / 2, 9);
    });

    it('uses full width for a portrait image', () => {
      const c = centerCrop(portrait);
      expect(c.w).toBe(1);
      expect(c.y).toBeCloseTo((2000 / 1200 - 0.25) / 2, 9);
    });

    it('caps width to full height for an 8:1 panorama', () => {
      const c = centerCrop(wide);
      expect(c.w).toBe(0.5);
      expect(c.x).toBe(0.25);
      expect(c.y).toBe(0);
      expect(isValidCrop(c, wide)).toBe(true);
    });
  });

  describe('maxCropWidth / minCropWidth / fractionHeight', () => {
    it('computes the cover-fit width limits', () => {
      expect(fractionHeight(landscape)).toBe(0.75);
      expect(maxCropWidth(landscape)).toBe(1);
      expect(minCropWidth(landscape)).toBe(0.25);
      expect(maxCropWidth(wide)).toBe(0.5);
      expect(minCropWidth(wide)).toBeCloseTo(0.125, 9);
    });

    it('applies the 320px floor on small images but never exceeds max width', () => {
      expect(minCropWidth(square)).toBeCloseTo(320 / 1200, 9);
      expect(minCropWidth({ width: 300, height: 300 })).toBe(1);
    });
  });

  describe('cropPixelRect', () => {
    it('returns an exact 4:1 pixel rectangle (shared fixture with the Ruby spec)', () => {
      const rect = cropPixelRect(crop(landscape, 0.025, 0.05, 0.5), landscape);
      expect(rect).toEqual({ left: 100, top: 200, width: 2000, height: 500 });
    });

    it('keeps the crop inside the image for a full-width 16:9 source', () => {
      const size = { width: 1600, height: 900 };
      const rect = cropPixelRect(centerCrop(size), size);
      expect(rect).toEqual({ left: 0, top: 250, width: 1600, height: 400 });
    });

    it('clamps rounding overflow inside the image', () => {
      const rect = cropPixelRect(crop({ width: 1000, height: 1000 }, 0.9999, 0.9999, 1), {
        width: 1000,
        height: 1000,
      });
      expect(rect.left + rect.width).toBeLessThanOrEqual(1000);
      expect(rect.top + rect.height).toBeLessThanOrEqual(1000);
    });
  });

  describe('displayDimensions', () => {
    it('caps large crops at 1600x400', () => {
      expect(displayDimensions(crop(landscape, 0, 0, 1), landscape)).toEqual({
        width: 1600,
        height: 400,
      });
    });

    it('never upscales a small crop and stays exactly 4:1', () => {
      const small = crop(square, 0, 0, 0.4);
      expect(displayDimensions(small, square)).toEqual({ width: 480, height: 120 });
      expect(displayDimensions(small, square).width / COVER_ASPECT).toBe(
        displayDimensions(small, square).height
      );
    });
  });

  describe('isValidCrop', () => {
    it('accepts a crop inside the bounds', () => {
      expect(isValidCrop(crop(landscape, 0.25, 0.25, 0.5), landscape)).toBe(true);
    });

    it('rejects x past the right edge', () => {
      expect(isValidCrop(crop(landscape, 0.6, 0, 0.5), landscape)).toBe(false);
    });

    it('rejects y past the bottom edge', () => {
      expect(isValidCrop(crop(landscape, 0, 0.7, 0.5), landscape)).toBe(false);
    });

    it('rejects negative positions', () => {
      expect(isValidCrop(crop(landscape, -0.1, 0, 0.5), landscape)).toBe(false);
    });

    it('rejects width wider than the image', () => {
      expect(isValidCrop(crop(landscape, 0, 0, 1.5), landscape)).toBe(false);
    });

    it('rejects width wider than an 8:1 source allows', () => {
      expect(isValidCrop(crop(wide, 0, 0, 0.75), wide)).toBe(false);
    });

    it('rejects a crop narrower than the minimum for the source', () => {
      expect(isValidCrop(crop(landscape, 0.4, 0.3, 0.1), landscape)).toBe(false);
    });

    it('rejects a crop below the absolute 320px floor on a small image', () => {
      expect(isValidCrop(crop({ width: 600, height: 600 }, 0, 0, 0.4), { width: 600, height: 600 })).toBe(
        false
      );
    });

    it('rejects non-finite values', () => {
      expect(isValidCrop(crop(landscape, Number.NaN, 0, 0.5), landscape)).toBe(false);
    });
  });

  describe('clampCrop', () => {
    it('clamps width and position into the valid ranges', () => {
      const clamped = clampCrop(crop(landscape, 0.9, 0.9, 0.01), landscape);
      expect(clamped.w).toBe(0.25);
      expect(clamped.x).toBe(0.75);
      expect(clamped.y).toBe(0.75 - 0.25 / 4);
      expect(isValidCrop(clamped, landscape)).toBe(true);
    });

    it('clamps width above cover-fit down to max', () => {
      expect(clampCrop(crop(landscape, 0, 0, 2), landscape).w).toBe(1);
    });
  });

  describe('panCrop', () => {
    it('moves the crop by pointer delta in stage-width fractions', () => {
      const start = crop(landscape, 0.25, 0.25, 0.5);
      const moved = panCrop(start, -64, -40, landscape, 640); // 640px stage
      expect(moved.x).toBeCloseTo(start.x - 0.1, 9);
      expect(moved.y).toBeCloseTo(start.y - 40 / 640, 9);
      expect(moved.w).toBe(start.w);
    });

    it('clamps at the edges', () => {
      const moved = panCrop(centerCrop(landscape), 9999, 9999, landscape, 640);
      expect(moved).toEqual(clampCrop({ x: 1, y: 1, w: 1 }, landscape));
    });

    it('is a no-op for a zero-width stage', () => {
      const start = centerCrop(landscape);
      expect(panCrop(start, 20, 20, landscape, 0)).toEqual(clampCrop(start, landscape));
    });
  });

  describe('zoomCrop / cropZoom', () => {
    it('zooms out to cover-fit at 1x', () => {
      const c = zoomCrop(crop(landscape, 0.25, 0.25, 0.5), 1, landscape);
      expect(c.w).toBe(1);
      expect(cropZoom(c, landscape)).toBe(1);
    });

    it('zooms in about the crop centre', () => {
      const start = centerCrop(landscape);
      const zoomed = zoomCrop(start, 2, landscape);
      expect(zoomed.w).toBeCloseTo(0.5, 9);
      expect(zoomed.x + zoomed.w / 2).toBeCloseTo(start.x + start.w / 2, 9);
      expect(zoomed.y + zoomed.w / 4 / 2).toBeCloseTo(start.y + start.w / 4 / 2, 9);
      expect(cropZoom(zoomed, landscape)).toBeCloseTo(2, 9);
    });

    it('clamps zoom to the allowed range', () => {
      expect(zoomCrop(centerCrop(landscape), 99, landscape).w).toBe(0.25);
      expect(zoomCrop(centerCrop(landscape), 0, landscape).w).toBe(1);
    });

    it('keeps the crop valid after zooming and panning repeatedly', () => {
      let c = centerCrop(landscape);
      c = zoomCrop(c, 3, landscape);
      c = panCrop(c, 500, -400, landscape, 400);
      c = zoomCrop(c, 1.5, landscape);
      c = panCrop(c, -100, 300, landscape, 400);
      expect(isValidCrop(c, landscape)).toBe(true);
    });
  });

  describe('outputCrop', () => {
    it('rounds to six decimals and clamps first', () => {
      const out = outputCrop(crop(landscape, 0.123456789, 0.1, 0.5), landscape);
      expect(out).toEqual({ x: 0.123457, y: 0.1, w: 0.5 });
    });
  });
});
