class CreateStoredFiles < ActiveRecord::Migration[7.2]
  def change
    create_table :stored_files, id: :string do |t|
      t.string :filename, null: false
      t.string :content_type, null: false
      t.integer :byte_size, null: false
      t.binary :data, null: false
      t.string :uploaded_by
      t.timestamps
    end
    add_index :stored_files, :uploaded_by
  end
end
