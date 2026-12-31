/**
 * 4:1 cover crop math — mirrors app/models/cover_crop.rb.
 *
 * All coordinates are fractions of the SOURCE IMAGE WIDTH: x/y are the
 * left/top edges, w is the crop width, and the crop height is always w / 4.
 * Keeping one unit keeps the 4:1 constraint to a single formula.
 */

export const COVER_ASPECT = 4;
export const COVER_TARGET_WIDTH = 1600;
export const COVER_TARGET_HEIGHT = 400;
export const COVER_MAX_ZOOM = 4;
export const COVER_MIN_CROP_PX = 320;
const EPSILON = 1e-6;

export interface CoverCrop {
  x: number;
  y: number;
  w: number;
}

export interface ImageSize {
  width: number;
  height: number;
}

function clamp(value: number, min: number, max: number): number {
  return Math.min(Math.max(value, min), max);
}

/** Fraction of the source width that is the full source height (H / W). */
export function fractionHeight(size: ImageSize): number {
  return size.height / size.width;
}

/** Widest 4:1 window that fits in the image (16:9 => 1, 8:1 => 0.5). */
export function maxCropWidth(size: ImageSize): number {
  return Math.min(1, COVER_ASPECT * fractionHeight(size));
}

/** Narrowest allowed window: 4x zoom from cover-fit, min 320 source px. */
export function minCropWidth(size: ImageSize): number {
  const max = maxCropWidth(size);
  return Math.min(Math.max(max / COVER_MAX_ZOOM, COVER_MIN_CROP_PX / size.width), max);
}

/** Default crop for images without a stored crop: centre at cover-fit width. */
export function centerCrop(size: ImageSize): CoverCrop {
  const w = maxCropWidth(size);
  return {
    x: (1 - w) / 2,
    y: (fractionHeight(size) - w / COVER_ASPECT) / 2,
    w,
  };
}

export function clampCrop(crop: CoverCrop, size: ImageSize): CoverCrop {
  const w = clamp(crop.w, minCropWidth(size), maxCropWidth(size));
  const maxX = Math.max(0, 1 - w);
  const maxY = Math.max(0, fractionHeight(size) - w / COVER_ASPECT);
  return {
    x: clamp(crop.x, 0, maxX),
    y: clamp(crop.y, 0, maxY),
    w,
  };
}

/** Move the crop window by a pointer delta measured in stage pixels. */
export function panCrop(
  crop: CoverCrop,
  dxPx: number,
  dyPx: number,
  size: ImageSize,
  stageWidthPx: number
): CoverCrop {
  if (stageWidthPx <= 0) return clampCrop(crop, size);
  return clampCrop(
    {
      x: crop.x + dxPx / stageWidthPx,
      y: crop.y + dyPx / stageWidthPx,
      w: crop.w,
    },
    size
  );
}

/** Current zoom level: 1 = cover-fit width, up to COVER_MAX_ZOOM. */
export function cropZoom(crop: CoverCrop, size: ImageSize): number {
  if (crop.w <= 0) return COVER_MAX_ZOOM;
  return clamp(maxCropWidth(size) / crop.w, 1, COVER_MAX_ZOOM);
}

/** Zoom about the crop centre (zoom 1..COVER_MAX_ZOOM). */
export function zoomCrop(crop: CoverCrop, zoom: number, size: ImageSize): CoverCrop {
  const clampedZoom = clamp(zoom, 1, COVER_MAX_ZOOM);
  const w = maxCropWidth(size) / clampedZoom;
  const centreX = crop.x + crop.w / 2;
  const centreY = crop.y + crop.w / COVER_ASPECT / 2;
  return clampCrop(
    {
      x: centreX - w / 2,
      y: centreY - w / COVER_ASPECT / 2,
      w,
    },
    size
  );
}

export interface CropPixelRect {
  left: number;
  top: number;
  width: number;
  height: number;
}

/** Integer source-pixel rect; width is always exactly 4x height. */
export function cropPixelRect(crop: CoverCrop, size: ImageSize): CropPixelRect {
  const height = Math.round((crop.w * size.width) / COVER_ASPECT);
  const width = height * COVER_ASPECT;
  const maxLeft = Math.max(size.width - width, 0);
  const maxTop = Math.max(size.height - height, 0);
  return {
    left: clamp(Math.round(crop.x * size.width), 0, maxLeft),
    top: clamp(Math.round(crop.y * size.width), 0, maxTop),
    width,
    height,
  };
}

/** Display dimensions of the server-generated variant (always 4:1). */
export function displayDimensions(crop: CoverCrop, size: ImageSize): ImageSize {
  const rect = cropPixelRect(crop, size);
  const outWidth = Math.min(
    COVER_TARGET_WIDTH,
    Math.floor(rect.width / COVER_ASPECT) * COVER_ASPECT
  );
  return { width: outWidth, height: outWidth / COVER_ASPECT };
}

/** Rounded crop payload for the API (six decimals, like CoverCrop#to_h). */
export function outputCrop(crop: CoverCrop, size: ImageSize): CoverCrop {
  const clamped = clampCrop(crop, size);
  const round = (value: number) => Math.round(value * 1e6) / 1e6;
  return { x: round(clamped.x), y: round(clamped.y), w: round(clamped.w) };
}

export function isValidCrop(crop: CoverCrop, size: ImageSize): boolean {
  if (![crop.x, crop.y, crop.w].every((v) => Number.isFinite(v))) return false;
  if (crop.w < minCropWidth(size) - EPSILON || crop.w > maxCropWidth(size) + EPSILON) return false;
  if (crop.x < -EPSILON || crop.x > 1 - crop.w + EPSILON) return false;
  if (crop.y < -EPSILON || crop.y > fractionHeight(size) - crop.w / COVER_ASPECT + EPSILON) {
    return false;
  }
  return true;
}
