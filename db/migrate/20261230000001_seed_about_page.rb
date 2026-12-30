class SeedAboutPage < ActiveRecord::Migration[8.1]
  ABOUT_BODY = <<~HTML.strip
    <p>This project was inspired by a few different things:</p>
    <p>1. My growing disdain for the big social media apps</p>
    <p>2. Wanting to recreate an old internet experience</p>
    <p>3. Other nerdy reasons that I'll probably write posts about!</p>
  HTML

  def up
    execute <<~SQL.squish
      INSERT INTO pages (slug, title, body, lock_version, created_at, updated_at)
      VALUES ('about', 'About', #{connection.quote(ABOUT_BODY)}, 0, NOW(), NOW())
      ON CONFLICT (slug) DO NOTHING
    SQL
  end

  def down
    # Note: rolling this back deletes any edited About content.
    execute "DELETE FROM pages WHERE slug = 'about'"
  end
end
