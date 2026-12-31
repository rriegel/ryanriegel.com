# Real-image helpers for cover-crop specs. Generates tiny JPEGs with libvips
# so ActiveStorage can analyze them and variants can actually be processed.
module CoverImageHelpers
  def build_cover_blob(width: 4000, height: 3000, filename: "cover.jpg", analyze: true)
    path = Rails.root.join("tmp", "spec-cover-#{SecureRandom.hex(6)}.jpg")
    Vips::Image.black(width, height).write_to_file(path.to_s)
    blob = ActiveStorage::Blob.create_and_upload!(
      io: File.open(path, "rb"),
      filename: filename,
      content_type: "image/jpeg"
    )
    blob.analyze if analyze
    blob
  ensure
    File.delete(path) if path && File.exist?(path)
  end

  def build_unanalyzable_blob(filename: "broken.png")
    ActiveStorage::Blob.create_and_upload!(
      io: StringIO.new("not an image"),
      filename: filename,
      content_type: "image/png"
    )
  end

  # Dimensions of a processed variant, read back with libvips.
  def variant_dimensions(variant)
    processed = variant.processed
    out = Rails.root.join("tmp", "spec-variant-#{SecureRandom.hex(6)}.jpg")
    File.binwrite(out, processed.download)
    image = Vips::Image.new_from_file(out.to_s)
    [ image.width, image.height ]
  ensure
    File.delete(out) if out && File.exist?(out)
  end
end

RSpec.configure do |config|
  config.include CoverImageHelpers
end
