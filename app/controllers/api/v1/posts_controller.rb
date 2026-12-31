class Api::V1::PostsController < ApplicationController
  before_action :authenticate_user!, only: [ :create, :update, :destroy, :send_newsletter ]
  before_action :set_post, only: [ :update, :destroy ]
  # Auth MUST run before set_post_for_show: the draft visibility scope
  # depends on current_user.
  before_action :optional_authenticate_user!, only: [ :index, :show ]
  before_action :set_post_for_show, only: [ :show ]

  def index
    # Admins can see all posts; public API only shows published
    posts = current_user ? Post.all : Post.published
    # Full-body list responses (RSS feed) are opt-in via include_body. Without
    # it, list responses stay excerpt-only. Public feed requests are always
    # published-only (no session cookie), so bodies never leak for drafts.
    include_body = params[:include_body] == "true"
    posts = posts.includes(:category, :tags, cover_image_attachment: :blob)

    # Filtering
    posts = posts.where(category_id: params[:category_id]) if params[:category_id].present?
    posts = posts.joins(:tags).where(tags: { id: params[:tag_id] }) if params[:tag_id].present?
    posts = posts.where("published_at >= ?", params[:start_date]) if params[:start_date].present?
    posts = posts.where("published_at <= ?", params[:end_date]) if params[:end_date].present?

    # Status filter (admin only)
    if params[:status].present? && current_user
      posts = posts.where(status: params[:status]) unless params[:status] == "all"
    end

    # Sorting
    sort_by = params[:sort_by] || "published_at"
    sort_dir = params[:sort_dir] == "asc" ? :asc : :desc
    posts = case sort_by
    when "title" then posts.order(title: sort_dir)
    when "created_at" then posts.order(created_at: sort_dir)
    else posts.order(published_at: sort_dir)
    end

    # Pagination
    page = [ params[:page].to_i, 1 ].max
    per_page = [ [ params[:per_page].to_i, 20 ].max, 100 ].min
    offset = (page - 1) * per_page

    total = posts.count
    posts = posts.offset(offset).limit(per_page)

    render json: {
      data: posts.map { |post| post_json(post, full: include_body) },
      meta: {
        current_page: page,
        per_page: per_page,
        total_entries: total,
        total_pages: (total.to_f / per_page).ceil
      }
    }
  end

  def show
    # Drafts are visible to authenticated users only (admin preview); for
    # anonymous visitors a draft is indistinguishable from a nonexistent
    # post (404 — no existence leak).
    return render json: { error: "Post not found" }, status: :not_found if @post.nil?

    render json: post_json(@post, full: true).merge(adjacent_posts(@post))
  end

  def create
    @post = Post.new(post_params)
    attach_cover_image_from_signed_id(@post)

    if @post.save
      render json: post_json(@post, full: true), status: :created
    else
      render json: { errors: @post.errors.full_messages }, status: :unprocessable_entity
    end
  end

  def update
    # Two-tab staleness check, done UP FRONT against the value set_post
    # loaded (the DB state at request start). It must run before the cover
    # attach below: attaching touches the row and bumps lock_version, which
    # would make the client's version look stale to its own request.
    posted_lock = post_params[:lock_version]
    # Strictly-behind check: a client version older than the DB row means a
    # genuine concurrent edit → 409. Written as `<` rather than `!=` so that
    # any server-side version bump a client couldn't observe (e.g. a future
    # background job touching the row after the response is built) can never
    # false-conflict the client's next save.
    if posted_lock.present? && posted_lock.to_i < @post.lock_version
      return render json: { error: "This post has been modified by someone else. Please reload and try again." },
                    status: :conflict
    end

    # Note: cover attach no longer touches the record (see
    # touch_attachment_records = false in application.rb), so attaching
    # cannot bump lock_version out from under this update.
    if params[:post][:cover_image_signed_id].present?
      attach_cover_image_from_signed_id(@post)
    end

    if @post.update(post_params.except(:lock_version))
      render json: post_json(@post, full: true)
    else
      render json: { errors: @post.errors.full_messages }, status: :unprocessable_entity
    end
  rescue ActiveRecord::StaleObjectError
    render json: { error: "This post has been modified by someone else. Please reload and try again." }, status: :conflict
  end

  def destroy
    @post.destroy
    head :no_content
  end

  # Email the post to every confirmed subscriber. Safe to re-call: already-sent
  # deliveries are skipped, failed ones are retried.
  def send_newsletter
    post = Post.find_by(slug: params[:slug])
    return render json: { error: "Post not found" }, status: :not_found if post.nil?
    return render json: { error: "Post must be published before sending." }, status: :unprocessable_entity unless post.published?

    result = NewsletterSender.new(post).call

    render json: {
      sent: result.sent,
      failed: result.failed,
      remaining: result.remaining,
      subscriber_count: Subscriber.confirmed.count
    }
  end

  private

  def set_post
    @post = Post.find_by!(slug: params[:slug])
  rescue ActiveRecord::RecordNotFound
    render json: { error: "Post not found" }, status: :not_found
  end

  # Drafts resolve for authenticated users (admin preview from the blog page and the edit page)
  # for non-admin users a draft is indistinguishable from a nonexistent post (nil = 404 in the action)
  def set_post_for_show
    scope = current_user ? Post.all : Post.published
    @post = scope.find_by(slug: params[:slug])
  end

  # Adjacent published posts for article-detail navigation, following the
  # same order as the public list (published_at DESC, id DESC as tiebreak).
  # newer_post = one step toward the top of the list; older_post = one step
  # down. Drafts never appear as neighbours and a draft preview gets nils.
  def adjacent_posts(post)
    return { newer_post: nil, older_post: nil } unless post.published? && post.published_at

    newer = Post.published
                .where("published_at > :at OR (published_at = :at AND id > :id)", at: post.published_at, id: post.id)
                .order(published_at: :asc, id: :asc)
                .first
    older = Post.published
                .where("published_at < :at OR (published_at = :at AND id < :id)", at: post.published_at, id: post.id)
                .order(published_at: :desc, id: :desc)
                .first

    {
      newer_post: newer && { title: newer.title, slug: newer.slug },
      older_post: older && { title: older.title, slug: older.slug }
    }
  end

  def post_params
    # cover_image_signed_id is NOT a Post attribute — it drives the explicit
    # attach_cover_image_from_signed_id call below. Permitting it here would
    # mass-assign an unknown attribute (ActiveModel::UnknownAttributeError,
    # 500 on create/update). Same for :cover_image (an attachment, not a
    # column). Both are read from the raw params by the attach helper.
    params.require(:post).permit(:title, :slug, :body, :excerpt, :status, :category_id,
                                     :published_at, :lock_version, tag_ids: [])
  end

  def servable_blob_url(blob)
    if Rails.env.production? && ENV["ASSET_HOST"].present?
      Rails.application.routes.url_helpers.rails_blob_url(blob, host: ENV["ASSET_HOST"])
    else
      Rails.application.routes.url_helpers.rails_blob_path(blob, only_path: true)
    end
  end

  def attach_cover_image_from_signed_id(post)
    return unless params[:post][:cover_image_signed_id].present?

    begin
      blob = ActiveStorage::Blob.find_signed!(params[:post][:cover_image_signed_id])
      post.cover_image.attach(blob)
    rescue ActiveRecord::RecordNotFound, ActiveSupport::MessageVerifier::InvalidSignature
      # Malformed signed ID raises InvalidSignature (not RecordNotFound —
      # that was a latent 500); a well-formed-but-unknown ID raises
      # RecordNotFound. Either way: post saves without a cover.
    end
  end

  def post_json(post, full: false)
    {
      id: post.id,
      title: post.title,
      slug: post.slug,
      excerpt: post.excerpt,
      body: full ? post.body : nil,
      status: post.status,
      published_at: post.published_at,
      newsletter_sent_at: post.newsletter_sent_at,
      lock_version: post.lock_version,
      # Relative blob path: same-origin in dev (rides the Astro proxy from any
      # browsing host) and correct under Astro's SSR fetch, where the Host Rails
      # sees is localhost:3000 regardless of the browser. Absolute URL only for
      # a production CDN host (see uploads_controller#servable_blob_url).
      cover_image: post.cover_image.attached? ? servable_blob_url(post.cover_image) : nil,
      # Raw blob metadata for RSS <enclosure> (which requires type + length) and
      # any other media-aware consumers. ActiveStorage tracks both on the blob.
      cover_image_content_type: post.cover_image.attached? ? post.cover_image.blob.content_type : nil,
      cover_image_byte_size: post.cover_image.attached? ? post.cover_image.blob.byte_size : nil,
      # Intrinsic dimensions (from ActiveStorage::Analyzer::ImageAnalyzer) so
      # the frontend can emit <img width height> and reserve the image's aspect
      # ratio before it loads — otherwise cover images pop in and push the
      # article list down (layout shift).
      cover_image_width: post.cover_image.attached? ? post.cover_image.blob.metadata["width"] : nil,
      cover_image_height: post.cover_image.attached? ? post.cover_image.blob.metadata["height"] : nil,
      category: post.category ? { name: post.category.name, slug: post.category.slug } : nil,
      tags: post.tags.map { |tag| { name: tag.name, slug: tag.slug } }
    }
  end
end
