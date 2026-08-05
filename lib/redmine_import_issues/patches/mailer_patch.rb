module RedmineImportIssues
  module Patches
    module MailerPatch
      def self.included(base)
        base.send :include, InstanceMethods
      end

      module InstanceMethods
        def import_issues_warn_finished(user, p)
          @p = p

          mail to: user,
               subject: "[#{p.project}] #{l(:label_import_issues_finished)} ##{p.id}"
        end
      end
    end
  end
end
