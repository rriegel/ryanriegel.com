class Post < ApplicationRecord
  include SanitizableBody

  belongs_to :category, optional: true
  has_many :post_tags, dependent: :destroy
  has_many :tags, through: :post_tags

  has_one_attached :cover_image

  validates :title, presence: true, uniqueness: true
  validates :slug, presence: true, uniqueness: true
  validates :body, presence: true
  validates :status, presence: true
  validate :acceptable_cover_image
  validate :acceptable_cover_crop

  enum :status, { draft: 0, published: 1 }

  before_validation :generate_slug, on: :create
  before_validation :clear_cover_crop_without_cover

  scope :published, -> { where(status: :published) }
  scope :drafts, -> { where(status: :draft) }
  scope :recent, -> { order(published_at: :desc) }

  # The stored 4:1 crop rectangle over the cover image. Falls back to a centre
  # crop derived from the blob's intrinsic dimensions when no crop is stored
  # (legacy covers). nil when there is no cover or the dimensions are unknown.
  def cover_crop_object
    return unless cover_image.attached?

    width, height = cover_source_dimensions
    return unless width && height

    if cover_crop_values?
      CoverCrop.new(source_width: width, source_height: height,
                    x: cover_crop_x, y: cover_crop_y, w: cover_crop_w)
    else
      CoverCrop.default_center(source_width: width, source_height: height)
    end
  end

  # The 4:1 display variant. The source blob is never modified, so the crop
  # can be changed (or cleared) later without re-uploading the image.
  def cover_variant
    crop = cover_crop_object
    return unless crop

    left, top, width, height = crop.to_pixels
    cover_image.variant(
      crop: [ left, top, width, height ],
      resize_to_limit: [ CoverCrop::TARGET_WIDTH, CoverCrop::TARGET_HEIGHT ]
    )
  end

  # Dimensions of the generated 4:1 variant (used for <img width height>).
  def cover_display_dimensions
    cover_crop_object&.output_dimensions
  end

  def cover_crop_values?
    cover_crop_x.present? || cover_crop_y.present? || cover_crop_w.present?
  end

  private

  def generate_slug
    return if self.slug.present?
    base_slug = title&.parameterize
    return unless base_slug.present?

    candidate = base_slug
    counter = 1
    while Post.exists?(slug: candidate)
      candidate = "#{base_slug}-#{counter}"
      counter += 1
    end
    self.slug = candidate
  end

  def acceptable_cover_image
    return unless cover_image.attached?

    unless cover_image.content_type.in?(%w[image/jpeg image/png image/webp])
      errors.add(:cover_image, "must be a JPEG, PNG, or WebP image")
      cover_image.purge
    end
  end

  def acceptable_cover_crop
    return unless cover_image.attached?
    return unless cover_crop_values?

    if [ cover_crop_x, cover_crop_y, cover_crop_w ].any?(&:blank?)
      errors.add(:cover_crop, "requires x, y, and w")
      return
    end

    width, height = cover_source_dimensions
    unless width && height
      errors.add(:cover_crop, "cannot be computed: cover image could not be analyzed")
      return
    end

    crop = CoverCrop.new(source_width: width, source_height: height,
                         x: cover_crop_x, y: cover_crop_y, w: cover_crop_w)
    crop.errors.each { |message| errors.add(:cover_crop, message) }
  end

  # [width, height] of the cover blob's intrinsic image, analyzing lazily for
  # blobs uploaded before analysis ran. nil when the image cannot be analyzed
  # (corrupt bytes, missing file) — callers treat that as "no usable cover".
  def cover_source_dimensions
    blob = cover_image.blob
    blob.analyze unless blob.analyzed?
    width = blob.metadata["width"]
    height = blob.metadata["height"]
    return nil unless width.present? && height.present?

    [ width, height ]
  rescue ActiveStorage::FileNotFoundError, Vips::Error
    nil
  end

  def clear_cover_crop_without_cover
    return if cover_image.attached?

    self.cover_crop_x = self.cover_crop_y = self.cover_crop_w = nil
  end
end
