class CreateSubscribers < ActiveRecord::Migration[8.1]
  def change
    create_table :subscribers do |t|
      t.string :email, null: false
      t.integer :status, null: false, default: 0
      t.string :confirmation_token, null: false
      t.string :unsubscribe_token, null: false
      t.datetime :confirmed_at
      t.datetime :unsubscribed_at
      t.timestamps
    end
    add_index :subscribers, :email, unique: true
    add_index :subscribers, :confirmation_token, unique: true
    add_index :subscribers, :unsubscribe_token, unique: true
  end
end
