# Import Issues Plugin for Redmine
# Copyright (C) 2013-2026 Redmine Services
#
# This program is free software; you can redistribute it and/or
# modify it under the terms of the GNU General Public License
# as published by the Free Software Foundation; either version 2
# of the License, or (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program; if not, write to the Free Software
# Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston, MA  02110-1301, USA.

class ImportIssuesController < ApplicationController
  before_action :find_project_by_project_id
  before_action :authorize
  before_action :load_import, except: %i[index create recover]
  helper :custom_fields
  include CustomFieldsHelper
  helper :attachments
  include AttachmentsHelper
  include TimelogHelper

  def index
    @import = ImportAction.new
    @trackers = @project.trackers
    @templates = ImportAction.load_templates(@project)
    @in_progress = ImportAction.where(user_id: User.current,
                                      status: %w[in_progress not_started validating validated failed], project_id: @project.id).limit(20)
  end

  def custom_fields_for_relation
    @custom_fields = @import.custom_fields_for_relation(params[:tracker_id])
    respond_to do |format|
      format.js # => renderá custom_fields_for_relation.js.erb
    end
  end

  def create
    unless params[:attachments].present?
      flash[:error] = l(:error_file_mandatory)
      return redirect_to project_import_issues_path(@project)
    end

    @import = ImportAction.new(import_params.merge(project: @project, user: User.current))
    @import.tracker = @project.trackers.find_by(id: @import.tracker_id)
    @import.save_attachments(params[:attachments])

    if @import.tracker && @import.check_file && @import.save
      redirect_to prepare_project_import_issue_path(@project, @import)
    else
      @import.destroy if @import.persisted?
      flash[:error] = l(:error_file_incorrect)
      redirect_to project_import_issues_path(@project)
    end
  rescue ImportIssuesEngine::ErrorLoadingFile
    @import&.destroy
    flash[:error] = l(:error_file_incorrect)
    redirect_to project_import_issues_path(@project)
  end

  def update
    options = params[:options] || {}
    @import.issue_fields = params[:fields] || {}
    @import.time_entries_fields = params[:time_entry] || {}
    @import.field_for_update = options[:field_for_update].presence
    @import.is_template = options[:save_as_template] == '1'
    @import.omit_registered = options[:omit_registered] == '1'

    @import.relation = params[:relation] == 'true'

    if @import.relation
      @import.relation_tracker = params[:relation_tracker]
      @import.relation_value = params[:relation_value]
      @import.relation_type = params[:relation_type]
    else
      @import.relation_tracker = nil
      @import.relation_value = nil
      @import.relation_type = nil
    end

    if @import.is_template?
      @import.name = options[:template_name] || ''
      @import.description = options[:template_description] || ''
    end
    # @import.save

    if @import.save # @import.all_required_fields_are_mapped?
      redirect_to overview_project_import_issue_path(@project, @import)
    else
      flash[:error] = l(:error_all_required_filled_not_mapped)
      redirect_to prepare_project_import_issue_path(@project, @import)
    end
  end

  def recover
    template = ImportAction.find_by(id: params[:id], project_id: @project.id, is_template: true)
    raise ActiveRecord::RecordNotFound unless template

    @import = template.clone_template
    if @import.save
      render :recover
    else
      flash[:error] = @import.errors.full_messages.to_sentence
      redirect_to project_import_issues_path(@project)
    end
  end

  def prepare
    @statuses = @import.tracker.issue_statuses
    @columns = @import.headers
    @sources = ImportIssuesEngine::SOURCES
    @fields_for_update = # << ["id", "ISSUE ID"]
      @import.custom_fields.select do |cf|
        %w[string int list].include?(cf.field_format)
      end
    @fields_for_time_entry = ImportAction::TIME_ENTRY_FIELDS
    @time_entry = TimeEntry.new(project: @project)
  end

  def overview
  end

  def validate
    return if @import.is_running?

    @import.user_id = User.current.id
    @import.save!
    # @import.start_process
    # @import.delay(:queue => 'validating').validate_process
    ProcessImportActionJob.perform_later @import.id
  end

  def import
    return if @import.is_running?

    @import.user_id = User.current.id
    @import.save!
    # @import.start_process
    # @import.delay(:queue => 'import').save_issues
    ProcessImportActionJob.perform_later @import.id, true
  end

  def log
    @filter = params[:f]
  end

  def check_process
    respond_to do |format|
      format.js { render json: { status: @import.status, progress: @import.progress } }
    end
  end

  def load_values_for_field
    @option = params[:option]

    @field_id = params[:custom_field_id]

    unless @option == 'ignore'
      # if custom_field_id is 0, it is a core field
      if params[:custom_field_id].to_i == 0
        @core_field = params[:custom_field_id].to_s
        @field_id = @core_field
        @name_of_field = @core_field

        @format = 'date' if %w[start_date due_date spent_on].include?(@core_field)
      else
        @custom_field = @import.custom_fields.find { |field| field.id == params[:custom_field_id].to_i }
        raise ActiveRecord::RecordNotFound unless @custom_field
        @custom_value = CustomValue.new({ custom_field: @custom_field,
                                          customized: Issue.new(tracker: @import.tracker,
                                                                project: @import.project) })
        @field_id = @custom_field.id
        @format = @custom_field.field_format
        @name_of_field = @custom_field.name
      end

      if @option == 'file'
        @headers = @import.headers.sort_by { |c| [c.first.to_s] }
        @headers.each do |c|
          c[0] = 'NO NAME COLUMN' if c[0].to_s.blank?
        end
        tmp_search = @headers.select { |h| h.first.to_s.upcase == @name_of_field.upcase }.flatten
        @selected_header = 0
        @selected_header = tmp_search.last if tmp_search.any?
      end
    end

    respond_to do |format|
      format.js
    end
  end

  def load_values_for_time_entry
    @option = params[:option]

    @field_id = params[:custom_field_id]

    unless @option == 'ignore'
      # if custom_field_id is 0, it is a core field
      if params[:custom_field_id].to_i == 0
        @core_field = params[:custom_field_id].to_s
        @field_id = @core_field
        @name_of_field = @core_field

        @format = 'date' if ['spent_on'].include?(@core_field)
      end

      if @option == 'file'
        @headers = @import.headers
        tmp_search = @headers.select { |h| h.first.upcase == @name_of_field.upcase }.flatten
        @selected_header = 0
        @selected_header = tmp_search.last if tmp_search.any?
      end
    end

    respond_to do |format|
      format.js
    end
  end

  def download
    file = @import.attachments.last
    raise ActiveRecord::RecordNotFound unless file
    send_file file.diskfile, filename: filename_for_content_disposition(file.filename),
                             type: detect_content_type(file),
                             disposition: (file.image? ? 'inline' : 'attachment')
  end

  def change_file_recover
    if params[:attachments].present?

      @import.save_attachments(params[:attachments])
      @import.save

      @import.attachments.first.destroy if @import.attachments.count > 1

      if @import.check_file
        redirect_to overview_project_import_issue_path(@project, @import)
      else
        @import.attachments.last&.destroy
        flash[:error] = l(:error_file_incorrect)
        render :recover, status: :unprocessable_entity
      end
    else
      flash[:error] = l(:error_file_mandatory)
      render :recover, status: :unprocessable_entity
    end
  rescue ImportIssuesEngine::ErrorLoadingFile
    @import.attachments.last&.destroy
    flash.now[:error] = l(:error_file_incorrect)
    render :recover, status: :unprocessable_entity
  end

  def change_file
    change_file_process

    redirect_to prepare_project_import_issue_path(@project, @import)
  end

  def destroy
    if @import.is_template? && !User.current.allowed_to?(:delete_issue_import_templates, @project)
      return deny_access
    end

    @import.destroy

    flash[:notice] = l(:label_import_deleted)
    redirect_to action: 'index'
  end

  private

  def import_params
    return {} unless params[:import].respond_to?(:permit)

    params.require(:import).permit(:tracker_id, :name, :description,
                                   :is_template, :template_id, :parent_id,
                                   :field_for_update, :omit_registered,
                                   :relation, :relation_type, :relation_tracker,
                                   :relation_value)
  end

  def load_import
    @import = ImportAction.where(project_id: @project.id).find(params[:id])
  end

  def change_file_process
    return unless params[:attachments].present?

    @import.save_attachments(params[:attachments])
    @import.save

    if @import.check_file
      @import.attachments.first.destroy if @import.attachments.count > 1
    else
      @import.attachments.last.destroy if @import.attachments.count > 1
      flash[:error] = l(:error_file_incorrect)
    end
  end

  def load_fields
    @core_values = {
      'assigned_to_id' => @project.assignable_users,
      'category_id' => @project.issue_categories,
      'fixed_version_id' => @project.shared_versions.sort,
      'done_ratio' => (0..10).to_a.collect { |r| ["#{r * 10} %", r * 10] }
    }
  end

  def detect_content_type(attachment)
    content_type = attachment.content_type
    content_type = Redmine::MimeType.of(attachment.filename) if content_type.blank?
    content_type.to_s
  end
end
