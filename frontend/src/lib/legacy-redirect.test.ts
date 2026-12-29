import { describe, expect, it } from "vitest";
import {
  legacyBlogRedirectTarget,
  legacyTaxonomyRedirectTarget,
} from "./legacy-redirect";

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

  it("redirects tag and category paths to the filtered index", () => {
    expect(legacyBlogRedirectTarget("/blog/tag/rails", "?page=2")).toBe(
      "/articles?tag=rails&page=2"
    );
    expect(legacyBlogRedirectTarget("/blog/category/tech", "")).toBe(
      "/articles?category=tech"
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

describe("legacyTaxonomyRedirectTarget", () => {
  it("redirects category pages to the filtered index", () => {
    expect(legacyTaxonomyRedirectTarget("/articles/category/tech", "")).toBe(
      "/articles?category=tech"
    );
  });

  it("redirects tag pages to the filtered index", () => {
    expect(legacyTaxonomyRedirectTarget("/articles/tag/rails", "")).toBe(
      "/articles?tag=rails"
    );
  });

  it("preserves unrelated query params such as page", () => {
    expect(
      legacyTaxonomyRedirectTarget("/articles/tag/rails", "?page=3")
    ).toBe("/articles?tag=rails&page=3");
  });

  it("handles a trailing slash", () => {
    expect(legacyTaxonomyRedirectTarget("/articles/category/tech/", "")).toBe(
      "/articles?category=tech"
    );
  });

  it("does not match article detail paths or the index", () => {
    expect(legacyTaxonomyRedirectTarget("/articles/post-slug", "")).toBeNull();
    expect(legacyTaxonomyRedirectTarget("/articles", "")).toBeNull();
    expect(
      legacyTaxonomyRedirectTarget("/articles/category/tech/extra", "")
    ).toBeNull();
  });
});
