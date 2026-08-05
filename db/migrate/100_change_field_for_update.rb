class ChangeFieldForUpdate < ActiveRecord::Migration[6.1]
  def up
    # No-op: schema change (integer → varchar) and the associated data
    # migration on template rows were already applied in production. Kept
    # to preserve the migration version number.
    return if columns(:import_actions).find { |c| c.name == 'field_for_update' }&.type == :string

    change_column :import_actions, :field_for_update, :string
  end


  def down
    return unless column_exists?(:import_actions, :field_for_update)

    change_column :import_actions, :field_for_update, :integer
  end
end
