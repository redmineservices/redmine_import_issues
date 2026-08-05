class ChangePermissions < ActiveRecord::Migration[6.1]
  def up
    rename_permissions(:atis_import_issues => :manage_issue_imports,
                       :import_issues_delete_templates => :delete_issue_import_templates,
                       :atis_import_issues_delete_templates => :delete_issue_import_templates)
  end

  def down
    rename_permissions(:manage_issue_imports => :atis_import_issues,
                       :delete_issue_import_templates => :atis_import_issues_delete_templates)
  end

  private

  def rename_permissions(mapping)
    Role.reset_column_information
    Role.find_each do |role|
      permissions = role.permissions.dup
      changed = false

      mapping.each do |old_permission, new_permission|
        next unless permissions.delete(old_permission)

        permissions << new_permission
        changed = true
      end

      if changed
        role.permissions = permissions
        role.save!
      end
    end
  end
end
