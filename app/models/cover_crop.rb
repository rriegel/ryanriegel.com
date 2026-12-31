# 4:1 cover crop rectangle over a source image.
#
# All coordinates are fractions of the SOURCE IMAGE WIDTH: x/y are the
# left/top edges, w is the crop width, and the crop height is always w / 4.
# Sharing one anisotropic-free unit keeps the 4:1 constraint to a single
# formula and makes the values independent of the display size.
#
# The same math is mirrored in frontend/src/lib/cover-crop.ts — keep both in
# sync (specs assert the same fixtures on both sides).
class CoverCrop
  ASPECT = 4
  TARGET_WIDTH = 1600
  TARGET_HEIGHT = 400
  MAX_ZOOM = 4.0
  MIN_CROP_PX = 320
  EPSILON = 1e-6

  attr_reader :source_width, :source_height, :x, :y, :w

  def initialize(source_width:, source_height:, x:, y:, w:)
    @source_width = source_width.to_f
    @source_height = source_height.to_f
    @x = x.to_f
    @y = y.to_f
    @w = w.to_f
  end

  # Fraction of the source width that is the full source height (H / W).
  def self.fraction_height(source_width, source_height)
    source_height.to_f / source_width.to_f
  end

  # Widest 4:1 window that fits in the image (e.g. 16:9 => 1.0, 8:1 => 0.5).
  def self.max_width(source_width, source_height)
    [ 1.0, ASPECT * fraction_height(source_width, source_height) ].min
  end

  # Narrowest allowed window: MAX_ZOOM from cover-fit, never below MIN_CROP_PX
  # source pixels, never narrower than max_width (so tiny sources still work).
  def self.min_width(source_width, source_height)
    max = max_width(source_width, source_height)
    [ [ max / MAX_ZOOM, MIN_CROP_PX.to_f / source_width ].max, max ].min
  end

  # Default crop for images without a stored crop: centre at cover-fit width.
  def self.default_center(source_width:, source_height:)
    width = max_width(source_width, source_height)
    new(
      source_width: source_width,
      source_height: source_height,
      x: (1 - width) / 2.0,
      y: (fraction_height(source_width, source_height) - width / ASPECT) / 2.0,
      w: width
    )
  end

  def max_width
    self.class.max_width(source_width, source_height)
  end

  def min_width
    self.class.min_width(source_width, source_height)
  end

  def fraction_height
    self.class.fraction_height(source_width, source_height)
  end

  def to_h
    { x: x.round(6), y: y.round(6), w: w.round(6) }
  end

  def within_bounds?
    x.between?(-EPSILON, 1 - w + EPSILON) &&
      y.between?(-EPSILON, fraction_height - w / ASPECT + EPSILON)
  end

  # [left, top, width, height] in integer source pixels; width is always
  # exactly 4x height so the downstream variant is an exact 4:1 crop.
  def to_pixels
    height = (w * source_width / ASPECT).round
    width = height * ASPECT
    max_left = [ source_width.to_i - width, 0 ].max
    max_top = [ source_height.to_i - height, 0 ].max
    left = (x * source_width).round.clamp(0, max_left)
    top = (y * source_width).round.clamp(0, max_top)
    [ left, top, width, height ]
  end

  # Display dimensions for the generated variant (always exactly 4:1, capped
  # at TARGET_WIDTH x TARGET_HEIGHT).
  def output_dimensions
    crop_width = to_pixels[2]
    out_width = [ TARGET_WIDTH, (crop_width / ASPECT) * ASPECT ].min
    [ out_width, out_width / ASPECT ]
  end

  def errors
    return [ "is invalid" ] unless [ x, y, w ].all?(&:finite?)

    messages = []
    messages << "is too small" if w < min_width - EPSILON
    messages << "is too large" if w > max_width + EPSILON
    messages << "is out of bounds" if messages.empty? && !within_bounds?
    messages
  end

  def valid?
    errors.empty?
  end
end
