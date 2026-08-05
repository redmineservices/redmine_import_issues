class ProcessImportActionJob < ApplicationJob
  queue_as :default

  def perform(import_action_id, process = false)
    import_action = ImportAction.find_by(id: import_action_id)
    return unless import_action&.start_process

    process ? import_action.save_issues : import_action.validate_process
  end
end
