class AddProgressToImportActions < ActiveRecord::Migration[6.1]
  def up
    return if column_exists?(:import_actions, :progress)
    add_column :import_actions, :progress, :integer, default: 0
  end


  def down
    remove_column :import_actions, :progress if column_exists?(:import_actions, :progress)
  end
end
