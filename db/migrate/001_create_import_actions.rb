class CreateImportActions < ActiveRecord::Migration[6.1]
  def up
    return if table_exists?(:import_actions)

    create_table :import_actions do |t|
      t.integer  :user_id
      t.integer  :project_id
      t.string   :status
      t.datetime :created_at
      t.integer  :tracker_id
      t.text     :headers
      t.text     :log
      t.boolean  :is_template
      t.string   :name
      t.text     :description
      t.integer  :parent_id
      t.text     :fields
      t.integer  :field_for_update
      t.integer  :template_id
      t.text     :time_entry_fields
    end
  end

  def down
    drop_table :import_actions if table_exists?(:import_actions)
  end
end
