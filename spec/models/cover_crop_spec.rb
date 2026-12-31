require "rails_helper"

RSpec.describe CoverCrop do
  def crop(width, height, x:, y:, w:)
    described_class.new(source_width: width, source_height: height, x: x, y: y, w: w)
  end

  describe ".default_center" do
    it "uses full width and a centred band for a 16:9 image" do
      c = described_class.default_center(source_width: 1600, source_height: 900)

      expect(c.w).to eq(1.0)
      expect(c.x).to eq(0.0)
      expect(c.y).to be_within(1e-9).of(0.15625) # (0.5625 - 0.25) / 2
      expect(c).to be_valid
    end

    it "uses full width and a centred band for a 4:3 image" do
      c = described_class.default_center(source_width: 4000, source_height: 3000)

      expect(c.w).to eq(1.0)
      expect(c.x).to eq(0.0)
      expect(c.y).to be_within(1e-9).of((0.75 - 0.25) / 2)
      expect(c).to be_valid
    end

    it "uses full width for a portrait image" do
      c = described_class.default_center(source_width: 1200, source_height: 2000)

      expect(c.w).to eq(1.0)
      expect(c.y).to be_within(1e-9).of((2000.0 / 1200 - 0.25) / 2)
      expect(c).to be_valid
    end

    it "caps width to full height for an 8:1 panorama" do
      c = described_class.default_center(source_width: 8000, source_height: 1000)

      expect(c.w).to eq(0.5) # 4 * H / W
      expect(c.x).to eq(0.25)
      expect(c.y).to eq(0.0)
      expect(c).to be_valid
    end
  end

  describe "#to_pixels" do
    it "returns an exact 4:1 pixel rectangle" do
      c = crop(4000, 3000, x: 0.025, y: 0.05, w: 0.5)

      expect(c.to_pixels).to eq([ 100, 200, 2000, 500 ])
    end

    it "keeps the crop inside the image for a full-width 16:9 source" do
      c = described_class.default_center(source_width: 1600, source_height: 900)
      left, top, width, height = c.to_pixels

      expect(width).to eq(1600)
      expect(height).to eq(400)
      expect(left).to eq(0)
      expect(top).to eq(250) # (900 - 400) / 2
      expect(width).to eq(height * 4)
    end

    it "clamps rounding overflow inside the image" do
      c = crop(1000, 1000, x: 0.9999, y: 0.9999, w: 1.0)
      left, top, width, height = c.to_pixels

      expect(left + width).to be <= 1000
      expect(top + height).to be <= 1000
    end
  end

  describe "#output_dimensions" do
    it "caps large crops at 1600x400" do
      c = crop(4000, 3000, x: 0.0, y: 0.0, w: 1.0)

      expect(c.output_dimensions).to eq([ 1600, 400 ])
    end

    it "never upscales a small crop and stays exactly 4:1" do
      c = crop(1200, 1200, x: 0.0, y: 0.0, w: 0.4) # 480px wide crop

      expect(c.output_dimensions).to eq([ 480, 120 ])
    end
  end

  describe "#valid?" do
    it "accepts a crop inside the bounds" do
      expect(crop(4000, 3000, x: 0.25, y: 0.25, w: 0.5)).to be_valid
    end

    it "rejects x past the right edge" do
      c = crop(4000, 3000, x: 0.6, y: 0.0, w: 0.5)

      expect(c).not_to be_valid
      expect(c.errors).to eq([ "is out of bounds" ])
    end

    it "rejects y past the bottom edge" do
      c = crop(4000, 3000, x: 0.0, y: 0.7, w: 0.5)

      expect(c).not_to be_valid
      expect(c.errors).to eq([ "is out of bounds" ])
    end

    it "rejects negative positions" do
      expect(crop(4000, 3000, x: -0.1, y: 0.0, w: 0.5)).not_to be_valid
    end

    it "rejects width wider than the image" do
      c = crop(4000, 3000, x: 0.0, y: 0.0, w: 1.5)

      expect(c).not_to be_valid
      expect(c.errors).to eq([ "is too large" ])
    end

    it "rejects width wider than an 8:1 source allows" do
      c = crop(8000, 1000, x: 0.0, y: 0.0, w: 0.75)

      expect(c).not_to be_valid
      expect(c.errors).to eq([ "is too large" ])
    end

    it "rejects a crop narrower than the minimum for the source" do
      c = crop(4000, 3000, x: 0.4, y: 0.3, w: 0.1) # 400px crop, max_w 1 => min 0.25

      expect(c).not_to be_valid
      expect(c.errors).to eq([ "is too small" ])
    end

    it "rejects a crop below the absolute 320px floor on a small image" do
      c = crop(600, 600, x: 0.0, y: 0.0, w: 0.4) # 240px crop

      expect(c).not_to be_valid
      expect(c.errors).to eq([ "is too small" ])
    end

    it "allows cover-fit on a source smaller than the pixel floor" do
      c = described_class.default_center(source_width: 300, source_height: 300)

      expect(c).to be_valid
      expect(c.w).to eq(1.0)
    end

    it "rejects non-finite values" do
      expect(crop(4000, 3000, x: Float::NAN, y: 0.0, w: 0.5)).not_to be_valid
    end
  end

  describe "#to_h" do
    it "rounds to six decimals" do
      c = crop(1600, 900, x: 0.123456789, y: 0.1, w: 0.987654321)

      expect(c.to_h).to eq({ x: 0.123457, y: 0.1, w: 0.987654 })
    end
  end
end
