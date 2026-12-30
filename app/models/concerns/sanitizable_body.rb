module SanitizableBody
  extend ActiveSupport::Concern

  # Tags allowed in rich-text bodies (posts and pages).
  ALLOWED_TAGS = %w[
    p br strong em u h1 h2 h3 h4 h5 h6 ul ol li a img blockquote code pre span div hr
    video audio source iframe
  ].freeze
  # sanitize's `attributes:` option takes a FLAT list applied to all
  # tags — a per-tag hash is silently ignored, which stripped every
  # attribute (img src/alt/class) from stored bodies. Protocol safety
  # (javascript: URLs etc.) stays enforced by rails-html-sanitizer's
  # default URI filter.
  ALLOWED_ATTRIBUTES = %w[
    href src alt title class controls poster width height frameborder
    allowfullscreen allow type loading data-embed
  ].freeze

  included do
    before_save :sanitize_body
  end

  private

  def sanitize_body
    return unless body_changed?

    # Strip dangerous HTML tags while allowing safe formatting and media
    self.body = ActionController::Base.helpers.sanitize(
      body,
      tags: ALLOWED_TAGS,
      attributes: ALLOWED_ATTRIBUTES
    )
  end
end
