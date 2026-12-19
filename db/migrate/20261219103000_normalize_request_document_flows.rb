class NormalizeRequestDocumentFlows < ActiveRecord::Migration[7.2]
  def up
    Workspace.reset_column_information
    Workspace.find_each(&:normalize_document_flows!)
  end

  def down
    # Document flows stay on the stored request records.
  end
end
