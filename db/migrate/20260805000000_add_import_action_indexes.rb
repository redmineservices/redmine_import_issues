class AddImportActionIndexes < ActiveRecord::Migration[6.1]
  def up
    add_index :import_actions, :project_id unless index_exists?(:import_actions, :project_id)
    add_index :import_actions, :user_id unless index_exists?(:import_actions, :user_id)
    add_index :import_actions, :template_id unless index_exists?(:import_actions, :template_id)
    add_index :import_actions, %i[project_id is_template], name: 'index_import_actions_on_project_and_template' unless
      index_exists?(:import_actions, %i[project_id is_template], name: 'index_import_actions_on_project_and_template')
  end

  def down
    remove_index :import_actions, name: 'index_import_actions_on_project_and_template' if
      index_exists?(:import_actions, %i[project_id is_template], name: 'index_import_actions_on_project_and_template')
    remove_index :import_actions, :template_id if index_exists?(:import_actions, :template_id)
    remove_index :import_actions, :user_id if index_exists?(:import_actions, :user_id)
    remove_index :import_actions, :project_id if index_exists?(:import_actions, :project_id)
  end
end
