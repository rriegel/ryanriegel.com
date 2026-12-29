import { describe, expect, it } from "vitest";
import { legacyBlogRedirectTarget } from "./legacy-redirect";

describe("legacyBlogRedirectTarget", () => {
  it("redirects the index to /articles", () => {
    expect(legacyBlogRedirectTarget("/blog", "")).toBe("/articles");
  });

  it("preserves the query string on the index", () => {
    expect(legacyBlogRedirectTarget("/blog", "?page=2")).toBe(
      "/articles?page=2"
    );
  });

  it("redirects article paths", () => {
    expect(legacyBlogRedirectTarget("/blog/post-slug", "")).toBe(
      "/articles/post-slug"
    );
  });

  it("redirects tag and category paths with query", () => {
    expect(legacyBlogRedirectTarget("/blog/tag/rails", "?page=2")).toBe(
      "/articles/tag/rails?page=2"
    );
    expect(legacyBlogRedirectTarget("/blog/category/tech", "")).toBe(
      "/articles/category/tech"
    );
  });

  it("handles a trailing slash", () => {
    expect(legacyBlogRedirectTarget("/blog/", "")).toBe("/articles/");
  });

  it("does not match lookalike prefixes", () => {
    expect(legacyBlogRedirectTarget("/blogger", "")).toBeNull();
    expect(legacyBlogRedirectTarget("/blogs", "")).toBeNull();
  });

  it("passes unrelated paths through", () => {
    expect(legacyBlogRedirectTarget("/articles", "")).toBeNull();
    expect(legacyBlogRedirectTarget("/", "")).toBeNull();
    expect(legacyBlogRedirectTarget("/about", "")).toBeNull();
  });
});
