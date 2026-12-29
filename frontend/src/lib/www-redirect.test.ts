import { describe, expect, it } from "vitest";
import { wwwRedirectTarget } from "./www-redirect";

describe("wwwRedirectTarget", () => {
  it("redirects www to apex preserving path and query", () => {
    expect(
      wwwRedirectTarget("www.ryanriegel.com", "/articles/post-slug", "?page=2")
    ).toBe("https://ryanriegel.com/articles/post-slug?page=2");
  });

  it("strips ports from the host header", () => {
    expect(wwwRedirectTarget("www.ryanriegel.com:443", "/", "")).toBe(
      "https://ryanriegel.com/"
    );
  });

  it("is case-insensitive", () => {
    expect(wwwRedirectTarget("WWW.RYANRIEGEL.COM", "/", "")).toBe(
      "https://ryanriegel.com/"
    );
  });

  it("passes the apex host through", () => {
    expect(wwwRedirectTarget("ryanriegel.com", "/", "")).toBeNull();
  });

  it("passes unrelated hosts through", () => {
    expect(wwwRedirectTarget("evil.example.com", "/", "")).toBeNull();
  });

  it("passes a missing host header through", () => {
    expect(wwwRedirectTarget(null, "/", "")).toBeNull();
  });
});
