class CreateWorkspaces < ActiveRecord::Migration[7.2]
  def change
    create_table :workspaces do |t|
      t.json :payload
      t.integer :version

      t.timestamps
    end
  end
end
