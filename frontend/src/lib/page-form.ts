import { ApiError } from './post-form';
import type { Page } from './api';

export interface PagePayload {
  page: {
    title: string;
    body: string;
    lock_version: number;
  };
}

export async function updatePage(slug: string, payload: PagePayload): Promise<Page> {
  const res = await fetch(`/api/v1/pages/${encodeURIComponent(slug)}`, {
    method: 'PATCH',
    credentials: 'include',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(payload),
  });
  const data = await res.json().catch(() => ({}));
  if (!res.ok) {
    const errors = Array.isArray((data as { errors?: string[] }).errors)
      ? (data as { errors: string[] }).errors
      : undefined;
    throw new ApiError(res.status, errors, (data as { error?: string }).error);
  }
  return data as Page;
}
