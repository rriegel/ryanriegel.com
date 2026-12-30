import { describe, it, expect, vi, afterEach } from 'vitest';
import { updatePage } from './page-form';
import { ApiError } from './post-form';

afterEach(() => {
  vi.restoreAllMocks();
});

describe('updatePage', () => {
  it('PATCHes the relative page endpoint with credentials and JSON body', async () => {
    const fetchMock = vi.fn().mockResolvedValue({
      ok: true,
      json: async () => ({ id: 1, slug: 'about', title: 'About', body: '<p>x</p>', lock_version: 2 }),
    });
    vi.stubGlobal('fetch', fetchMock);

    const result = await updatePage('about', {
      page: { title: 'About', body: '<p>x</p>', lock_version: 1 },
    });

    expect(fetchMock).toHaveBeenCalledWith(
      '/api/v1/pages/about',
      expect.objectContaining({
        method: 'PATCH',
        credentials: 'include',
        headers: { 'Content-Type': 'application/json' },
      })
    );
    expect(result.lock_version).toBe(2);
  });

  it('throws ApiError with server message on failure', async () => {
    vi.stubGlobal(
      'fetch',
      vi.fn().mockResolvedValue({
        ok: false,
        status: 409,
        json: async () => ({ error: 'This page has been modified in another tab.' }),
      })
    );

    await expect(
      updatePage('about', { page: { title: 'About', body: '<p>x</p>', lock_version: 0 } })
    ).rejects.toMatchObject({ status: 409, message: 'This page has been modified in another tab.' });
  });

  it('surfaces validation errors as ApiError.errors', async () => {
    vi.stubGlobal(
      'fetch',
      vi.fn().mockResolvedValue({
        ok: false,
        status: 422,
        json: async () => ({ errors: ['Body can\'t be blank'] }),
      })
    );

    const err = await updatePage('about', {
      page: { title: 'About', body: '', lock_version: 0 },
    }).catch((e) => e);

    expect(err).toBeInstanceOf(ApiError);
    expect(err.errors).toEqual(["Body can't be blank"]);
  });
});
