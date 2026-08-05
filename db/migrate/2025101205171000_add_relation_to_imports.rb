class AddRelationToImports < ActiveRecord::Migration[6.1]
  def up
    add_column :import_actions, :relation,         :boolean, default: false unless column_exists?(:import_actions, :relation)
    add_column :import_actions, :relation_type,    :string                  unless column_exists?(:import_actions, :relation_type)
    add_column :import_actions, :relation_tracker, :integer                 unless column_exists?(:import_actions, :relation_tracker)
    add_column :import_actions, :relation_value,   :string                  unless column_exists?(:import_actions, :relation_value)
  end


  def down
    %i[relation relation_type relation_tracker relation_value].each do |column|
      remove_column :import_actions, column if column_exists?(:import_actions, column)
    end
  end
end
