import { useCallback, useEffect, useRef, useState } from 'react';
import {
  COVER_ASPECT,
  COVER_MAX_ZOOM,
  centerCrop,
  clampCrop,
  cropZoom,
  outputCrop,
  panCrop,
  zoomCrop,
  type CoverCrop,
  type ImageSize,
} from '../../lib/cover-crop';

interface CoverCropEditorProps {
  /** Original (uncropped) image URL. */
  src: string;
  /** Stored crop, or null to start from the default centre crop. */
  crop: CoverCrop | null;
  /** Emits rounded crop values on user interaction only. */
  onChange: (crop: CoverCrop) => void;
  onError?: (message: string) => void;
}

const STAGE_MAX_HEIGHT_PX = 420;

interface DragState {
  pointerId: number;
  startX: number;
  startY: number;
  startCrop: CoverCrop;
  stageWidth: number;
}

export default function CoverCropEditor({ src, crop, onChange, onError }: CoverCropEditorProps) {
  const [size, setSize] = useState<ImageSize | null>(null);
  const [cropState, setCropState] = useState<CoverCrop | null>(crop);
  const [error, setError] = useState<string | null>(null);
  const stageRef = useRef<HTMLDivElement>(null);
  const dragRef = useRef<DragState | null>(null);

  // A new image resets the local crop to the stored value (or the centre
  // default, which is applied once the natural dimensions are known).
  useEffect(() => {
    setSize(null);
    setCropState(crop);
    setError(null);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [src]);

  const emit = useCallback(
    (next: CoverCrop) => {
      if (!size) return;
      const clamped = clampCrop(next, size);
      setCropState(clamped);
      onChange(outputCrop(clamped, size));
    },
    [onChange, size]
  );

  const handleError = () => {
    const message = 'Could not load cover image for cropping.';
    setError(message);
    onError?.(message);
  };

  const handleLoad = (event: React.SyntheticEvent<HTMLImageElement>) => {
    const img = event.currentTarget;
    const natural: ImageSize = { width: img.naturalWidth, height: img.naturalHeight };
    if (!natural.width || !natural.height) {
      handleError();
      return;
    }
    setSize(natural);
    if (!cropState) setCropState(centerCrop(natural));
  };

  const stageWidthPx = () => stageRef.current?.getBoundingClientRect().width ?? 0;

  const handlePointerDown = (event: React.PointerEvent<HTMLDivElement>) => {
    if (!size || !cropState) return;
    const width = stageWidthPx();
    if (width <= 0) return;
    dragRef.current = {
      pointerId: event.pointerId,
      startX: event.clientX,
      startY: event.clientY,
      startCrop: clampCrop(cropState, size),
      stageWidth: width,
    };
    try {
      event.currentTarget.setPointerCapture?.(event.pointerId);
    } catch {
      // jsdom / browsers without pointer capture support
    }
  };

  const handlePointerMove = (event: React.PointerEvent<HTMLDivElement>) => {
    const drag = dragRef.current;
    if (!drag || drag.pointerId !== event.pointerId || !size) return;
    emit(
      panCrop(
        drag.startCrop,
        event.clientX - drag.startX,
        event.clientY - drag.startY,
        size,
        drag.stageWidth
      )
    );
  };

  const endDrag = (event: React.PointerEvent<HTMLDivElement>) => {
    const drag = dragRef.current;
    if (!drag || drag.pointerId !== event.pointerId) return;
    dragRef.current = null;
    try {
      event.currentTarget.releasePointerCapture?.(event.pointerId);
    } catch {
      // ignore
    }
  };

  const handleKeyDown = (event: React.KeyboardEvent<HTMLDivElement>) => {
    if (!size || !cropState) return;
    const current = clampCrop(cropState, size);
    const step = event.shiftKey ? 40 : 10;

    switch (event.key) {
      case 'ArrowLeft':
        event.preventDefault();
        emit(panCrop(current, -step, 0, size, stageWidthPx()));
        break;
      case 'ArrowRight':
        event.preventDefault();
        emit(panCrop(current, step, 0, size, stageWidthPx()));
        break;
      case 'ArrowUp':
        event.preventDefault();
        emit(panCrop(current, 0, -step, size, stageWidthPx()));
        break;
      case 'ArrowDown':
        event.preventDefault();
        emit(panCrop(current, 0, step, size, stageWidthPx()));
        break;
      case '+':
      case '=':
        event.preventDefault();
        emit(zoomCrop(current, cropZoom(current, size) + 0.25, size));
        break;
      case '-':
      case '_':
        event.preventDefault();
        emit(zoomCrop(current, cropZoom(current, size) - 0.25, size));
        break;
      case '0':
        event.preventDefault();
        emit(centerCrop(size));
        break;
      default:
        break;
    }
  };

  const effectiveCrop = size && cropState ? clampCrop(cropState, size) : null;
  const zoom = effectiveCrop && size ? cropZoom(effectiveCrop, size) : 1;
  const ratio = size ? size.width / size.height : COVER_ASPECT;
  const stageWidthLimit = Math.round(STAGE_MAX_HEIGHT_PX * ratio);

  const setZoom = (nextZoom: number) => {
    if (!size || !effectiveCrop) return;
    emit(zoomCrop(effectiveCrop, nextZoom, size));
  };

  const stageStyle: React.CSSProperties = {
    aspectRatio: size ? `${size.width} / ${size.height}` : `${COVER_ASPECT} / 1`,
    width: `min(100%, ${size ? stageWidthLimit : STAGE_MAX_HEIGHT_PX * COVER_ASPECT}px)`,
  };

  return (
    <div className="cover-crop-editor">
      {error ? (
        <div className="cover-crop-error" role="alert">
          {error}
        </div>
      ) : (
        <div className="cover-crop-stage-wrap">
          <div
            ref={stageRef}
            className="cover-crop-stage"
            style={stageStyle}
            role="group"
            aria-label="Cover crop area"
            tabIndex={0}
            onPointerDown={handlePointerDown}
            onPointerMove={handlePointerMove}
            onPointerUp={endDrag}
            onPointerCancel={endDrag}
            onKeyDown={handleKeyDown}
          >
            <img
              src={src}
              alt=""
              className="cover-crop-image"
              data-testid="cover-crop-image"
              draggable={false}
              onLoad={handleLoad}
              onError={handleError}
            />
            {effectiveCrop && size && (
              <div
                className="cover-crop-window"
                data-testid="cover-crop-window"
                data-crop-x={effectiveCrop.x}
                data-crop-y={effectiveCrop.y}
                data-crop-w={effectiveCrop.w}
                style={{
                  left: `${effectiveCrop.x * 100}%`,
                  top: `${effectiveCrop.y * ratio * 100}%`,
                  width: `${effectiveCrop.w * 100}%`,
                  height: `${(effectiveCrop.w / COVER_ASPECT) * ratio * 100}%`,
                }}
              />
            )}
          </div>
        </div>
      )}

      {size && effectiveCrop && !error && (
        <div className="cover-crop-controls">
          <label className="cover-crop-zoom">
            <span>Zoom</span>
            <input
              type="range"
              min={1}
              max={COVER_MAX_ZOOM}
              step={0.01}
              value={zoom}
              aria-label="Zoom"
              onChange={(event) => setZoom(Number(event.target.value))}
            />
          </label>
          <button
            type="button"
            className="btn-secondary"
            aria-label="Zoom out"
            onClick={() => setZoom(zoom - 0.25)}
          >
            −
          </button>
          <button
            type="button"
            className="btn-secondary"
            aria-label="Zoom in"
            onClick={() => setZoom(zoom + 0.25)}
          >
            +
          </button>
          <button type="button" className="btn-secondary" onClick={() => setZoom(1)}>
            Fit
          </button>
          <button type="button" className="btn-secondary" onClick={() => emit(centerCrop(size))}>
            Reset
          </button>
          <span className="cover-crop-hint">Drag the photo to reposition · 4:1 crop</span>
        </div>
      )}
    </div>
  );
}
