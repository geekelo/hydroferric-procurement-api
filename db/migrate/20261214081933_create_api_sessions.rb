class CreateApiSessions < ActiveRecord::Migration[7.2]
  def change
    create_table :api_sessions do |t|
      t.string :token
      t.string :user_external_id
      t.datetime :last_seen_at

      t.timestamps
    end
    add_index :api_sessions, :token, unique: true
  end
end
