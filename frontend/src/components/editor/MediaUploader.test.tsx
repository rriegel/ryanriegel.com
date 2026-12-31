import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import { render, screen, cleanup, fireEvent } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { createElement } from 'react';
import MediaUploader from './MediaUploader';
import { uploadToActiveStorage } from '../../lib/activestorage';

vi.mock('../../lib/activestorage', () => ({
  uploadToActiveStorage: vi.fn(),
}));

const uploadMock = vi.mocked(uploadToActiveStorage);

function renderUploader(overrides: Partial<Parameters<typeof MediaUploader>[0]> = {}) {
  const props = {
    signedId: null as string | null,
    sourceUrl: null as string | null,
    crop: null as Parameters<typeof MediaUploader>[0]['crop'],
    onChange: vi.fn(),
    ...overrides,
  };
  const utils = render(createElement(MediaUploader, props));
  return { ...utils, props };
}

function chooseFile(file: File) {
  const input = document.querySelector('input[type="file"]') as HTMLInputElement;
  Object.defineProperty(input, 'files', { value: [file], configurable: true });
  input.dispatchEvent(new Event('change', { bubbles: true }));
}

describe('MediaUploader', () => {
  beforeEach(() => {
    cleanup();
    uploadMock.mockReset();
  });

  afterEach(() => {
    vi.restoreAllMocks();
  });

  it('shows the dropzone when there is no cover image', () => {
    renderUploader();
    expect(screen.getByText(/Drag & drop a cover image/)).toBeInTheDocument();
    expect(screen.getByRole('button', { name: 'Choose file' })).toBeInTheDocument();
  });

  it('shows the crop editor with Replace and Remove when a cover exists', () => {
    renderUploader({ sourceUrl: 'http://localhost:3000/rails/active_storage/blobs/x/cover.jpg' });

    expect(screen.getByRole('group', { name: 'Cover crop area' })).toBeInTheDocument();
    expect(screen.getByRole('button', { name: 'Replace' })).toBeInTheDocument();
    expect(screen.getByRole('button', { name: 'Remove' })).toBeInTheDocument();
  });

  it('Remove clears the cover and flags removal', async () => {
    const user = userEvent.setup();
    const { props } = renderUploader({ sourceUrl: 'http://x/cover.jpg' });

    await user.click(screen.getByRole('button', { name: 'Remove' }));

    expect(props.onChange).toHaveBeenCalledWith({
      signedId: null,
      sourceUrl: null,
      crop: null,
      removed: true,
    });
  });

  it('rejects non-image files with a visible error', async () => {
    const { props } = renderUploader();
    chooseFile(new File(['pdf'], 'doc.pdf', { type: 'application/pdf' }));

    expect(await screen.findByRole('alert')).toHaveTextContent(
      'Cover image must be an image'
    );
    expect(props.onChange).not.toHaveBeenCalled();
  });

  it('rejects files over 10 MB', async () => {
    renderUploader();
    const big = new File(['x'], 'huge.png', { type: 'image/png' });
    Object.defineProperty(big, 'size', { value: 11 * 1024 * 1024 });
    chooseFile(big);

    expect(await screen.findByRole('alert')).toHaveTextContent('File too large');
  });

  it('uploads a new cover and resets the crop', async () => {
    uploadMock.mockResolvedValue({
      signedId: 'blob-signed-id',
      url: '/rails/active_storage/blobs/redirect/y/new.jpg',
    });
    const { props } = renderUploader();

    chooseFile(new File(['x'], 'new.jpg', { type: 'image/jpeg' }));

    await vi.waitFor(() => {
      expect(props.onChange).toHaveBeenCalledWith({
        signedId: 'blob-signed-id',
        sourceUrl: '/rails/active_storage/blobs/redirect/y/new.jpg',
        crop: null,
      });
    });
  });

  it('surfaces upload failures', async () => {
    uploadMock.mockRejectedValue(new Error('Upload failed: 500'));
    const { props } = renderUploader();

    chooseFile(new File(['x'], 'new.jpg', { type: 'image/jpeg' }));

    expect(await screen.findByRole('alert')).toHaveTextContent('Upload failed: 500');
    expect(props.onChange).not.toHaveBeenCalled();
  });

  it('passes crop changes from the editor up with the current image identity', () => {
    const { props } = renderUploader({
      signedId: 'signed-1',
      sourceUrl: '/rails/active_storage/blobs/redirect/x/cover.jpg',
    });
    const img = screen.getByTestId('cover-crop-image') as HTMLImageElement;
    Object.defineProperty(img, 'naturalWidth', { configurable: true, value: 1600 });
    Object.defineProperty(img, 'naturalHeight', { configurable: true, value: 900 });
    fireEvent.load(img);

    fireEvent.click(screen.getByRole('button', { name: 'Zoom in' }));

    expect(props.onChange).toHaveBeenLastCalledWith({
      signedId: 'signed-1',
      sourceUrl: '/rails/active_storage/blobs/redirect/x/cover.jpg',
      crop: { x: 0.1, y: 0.18125, w: 0.8 },
    });
  });
});
