# Be sure to restart your server when you modify this file.

# Cross-Origin Resource Sharing (CORS).
#
# Development only: the Astro dev server on :4321 proxies browser requests to
# Rails and the browser attaches its Origin header to them.
#
# Production is single-origin — kamal-proxy routes /api and
# /rails/active_storage on ryanriegel.com to the same host that serves the
# pages — so there is no cross-origin caller and NO origin should be trusted
# there. Leaving the dev origin registered in production would let anything
# served on the admin's own localhost:4321 (a stray dev server, another
# project's vite/astro dev process) make credentialed cross-origin calls
# against the production API with the admin's cookies.
if Rails.env.development?
  Rails.application.config.middleware.insert_before 0, Rack::Cors do
    allow do
      origins "http://localhost:4321"

      resource "*",
        headers: :any,
        methods: [ :get, :post, :put, :patch, :delete, :options, :head ],
        credentials: true
    end
  end
end
