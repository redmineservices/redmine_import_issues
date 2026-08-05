class AddOmitRegisteredToImportActions < ActiveRecord::Migration[6.1]
  def up
    return if column_exists?(:import_actions, :omit_registered)
    add_column :import_actions, :omit_registered, :boolean, default: false
  end


  def down
    remove_column :import_actions, :omit_registered if column_exists?(:import_actions, :omit_registered)
  end
end
