class AddCoverCropToPosts < ActiveRecord::Migration[8.1]
  def change
    add_column :posts, :cover_crop_x, :float
    add_column :posts, :cover_crop_y, :float
    add_column :posts, :cover_crop_w, :float
  end
end
