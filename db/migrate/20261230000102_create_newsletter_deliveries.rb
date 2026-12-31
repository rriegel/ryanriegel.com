class CreateNewsletterDeliveries < ActiveRecord::Migration[8.1]
  def change
    create_table :newsletter_deliveries do |t|
      t.references :post, null: false, foreign_key: true
      t.references :subscriber, null: false, foreign_key: true
      t.integer :status, null: false, default: 0
      t.text :error
      t.datetime :sent_at
      t.timestamps
    end
    add_index :newsletter_deliveries, [ :post_id, :subscriber_id ],
              unique: true, name: "index_newsletter_deliveries_on_post_and_subscriber"
  end
end
