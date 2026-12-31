const API_BASE = import.meta.env.API_URL || 'http://localhost:3000';

export interface AdjacentPost {
  title: string;
  slug: string;
}

export interface Post {
  id: number;
  title: string;
  slug: string;
  excerpt: string | null;
  body?: string;
  status: string;
  published_at: string | null;
  cover_image: string | null;
  cover_image_content_type?: string | null;
  cover_image_byte_size?: number | null;
  cover_image_width?: number | null;
  cover_image_height?: number | null;
  /** Show-only: original (uncropped) image URL for the admin crop editor. */
  cover_image_source_url?: string | null;
  /** Show-only: stored 4:1 crop (null = default centre crop). */
  cover_crop?: { x: number; y: number; w: number } | null;
  category: { name: string; slug: string } | null;
  tags: { name: string; slug: string }[];
  // Only returned by GET /api/v1/posts/:slug — nearest published neighbours
  // in list order (published_at DESC, id DESC). null at either end.
  newer_post?: AdjacentPost | null;
  older_post?: AdjacentPost | null;
}

export interface Category {
  id: number;
  name: string;
  slug: string;
}

export interface Tag {
  id: number;
  name: string;
  slug: string;
}

export interface PaginationMeta {
  current_page: number;
  per_page: number;
  total_entries: number;
  total_pages: number;
}

export interface PostsResponse {
  data: Post[];
  meta: PaginationMeta;
}

async function fetchApi<T>(path: string): Promise<T> {
  const res = await fetch(`${API_BASE}${path}`, {
    credentials: 'include',
  });
  if (!res.ok) {
    throw new Error(`API error: ${res.status} ${res.statusText}`);
  }
  return res.json() as Promise<T>;
}

async function fetchApiWithBody<T>(
  path: string,
  method: string,
  body?: Record<string, unknown>
): Promise<T> {
  const res = await fetch(`${API_BASE}${path}`, {
    method,
    credentials: 'include',
    headers: {
      'Content-Type': 'application/json',
    },
    body: body ? JSON.stringify(body) : undefined,
  });
  if (!res.ok) {
    throw new Error(`API error: ${res.status} ${res.statusText}`);
  }
  return res.json() as Promise<T>;
}

export interface LoginResponse {
  status: { code: number; message: string };
  data: { user: { id: number; email: string } };
}

export async function login(email: string, password: string): Promise<LoginResponse> {
  return fetchApiWithBody<LoginResponse>('/api/v1/login', 'POST', {
    user: { email, password },
  });
}

export async function logout(): Promise<void> {
  await fetchApiWithBody<void>('/api/v1/logout', 'DELETE');
}

export async function getAdminPosts(
  page: number = 1,
  perPage: number = 20,
  status?: string,
  sortBy: string = 'published_at',
  sortDir: string = 'desc'
): Promise<PostsResponse> {
  let query = `/api/v1/posts?page=${page}&per_page=${perPage}&sort_by=${sortBy}&sort_dir=${sortDir}`;
  if (status && status !== 'all') {
    query += `&status=${status}`;
  }
  return fetchApi<PostsResponse>(query);
}

export interface PostFilters {
  categoryId?: number;
  tagId?: number;
}

export async function getPosts(
  page: number = 1,
  perPage: number = 10,
  filters: PostFilters = {}
): Promise<PostsResponse> {
  const params = new URLSearchParams({
    page: String(page),
    per_page: String(perPage),
  });
  if (filters.categoryId) params.set('category_id', String(filters.categoryId));
  if (filters.tagId) params.set('tag_id', String(filters.tagId));
  return fetchApi<PostsResponse>(`/api/v1/posts?${params.toString()}`);
}

// Feed consumer: opts into full sanitized HTML bodies (see posts_controller#index).
export async function getFeedPosts(perPage: number = 20): Promise<PostsResponse> {
  return fetchApi<PostsResponse>(`/api/v1/posts?page=1&per_page=${perPage}&include_body=true`);
}

export async function getPostsByCategory(categoryId: number, page: number = 1): Promise<PostsResponse> {
  return fetchApi<PostsResponse>(`/api/v1/posts?category_id=${categoryId}&page=${page}`);
}

export async function getPostsByTag(tagId: number, page: number = 1): Promise<PostsResponse> {
  return fetchApi<PostsResponse>(`/api/v1/posts?tag_id=${tagId}&page=${page}`);
}

export async function getPost(slug: string, cookie?: string): Promise<Post> {
  // Optional forwarded cookie lets the SSR fetch authenticate so admins can
  // preview draft posts from the blog view.
  const res = await fetch(`${API_BASE}/api/v1/posts/${encodeURIComponent(slug)}`, {
    credentials: 'include',
    headers: cookie ? { Cookie: cookie } : undefined,
  });
  if (!res.ok) {
    throw new Error(`API error: ${res.status} ${res.statusText}`);
  }
  return res.json() as Promise<Post>;
}

export async function getCategories(): Promise<Category[]> {
  return fetchApi<Category[]>('/api/v1/categories');
}

export async function getTags(): Promise<Tag[]> {
  return fetchApi<Tag[]>('/api/v1/tags');
}

export interface Page {
  id: number;
  slug: string;
  title: string;
  body: string;
  lock_version: number;
  updated_at: string;
}

export async function getPage(slug: string): Promise<Page> {
  const res = await fetch(`${API_BASE}/api/v1/pages/${encodeURIComponent(slug)}`, {
    credentials: 'include',
  });
  if (!res.ok) {
    throw new Error(`API error: ${res.status} ${res.statusText}`);
  }
  return res.json() as Promise<Page>;
}
