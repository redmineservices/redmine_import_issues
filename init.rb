require 'redmine'

plugin_lib = File.expand_path('lib', __dir__)
$LOAD_PATH.unshift(plugin_lib) unless $LOAD_PATH.include?(plugin_lib)

require 'import_issues_engine'
require 'redmine_import_issues/patches/mailer_patch'

# Top-level patch application (per feedback_redmine6_plugin_patch_pattern:
# nested Rails.configuration.to_prepare silently no-ops in Redmine 6).
unless Mailer.include?(RedmineImportIssues::Patches::MailerPatch)
  Mailer.include(RedmineImportIssues::Patches::MailerPatch)
end

Redmine::Plugin.register :redmine_import_issues do
  name        'Redmine Import Issues'
  author      'Redmine Services'
  description 'Imports issues and time entries from XLS, XLSX and ODS spreadsheets'
  version     '2.0.0'
  url         'https://github.com/redmineservices/redmine_import_issues'
  author_url  'https://github.com/redmineservices'
  requires_redmine version_or_higher: '5.0.0'

  project_module :redmine_import_issues do
    permission :manage_issue_imports,
               { import_issues: %i[index prepare change_file_recover recover download
                                   overview create change_file load_values_for_field
                                   load_values_for_time_entry update validate import
                                   check_process log destroy custom_fields_for_relation] }
    permission :delete_issue_import_templates,
               { import_issues: [:destroy] }

    menu :project_menu, :import_issues,
         { controller: 'import_issues', action: 'index' },
         caption: :label_import_issues,
         param: :project_id

    menu :top_menu, :import_issues_log,
         { controller: 'import_actions', action: 'index' },
         caption: :label_import_actions_log,
         if: proc { User.current.admin? }
  end
end
