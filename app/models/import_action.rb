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

class ImportAction < (defined?(ApplicationRecord) ? ApplicationRecord : ActiveRecord::Base)
  # Redmine 6 moved acts_as_attachable / acts_as_watchable / etc. from
  # ActiveRecord::Base to ApplicationRecord (lib/plugins/acts_as_attachable/
  # init.rb:22). Inheriting from ActiveRecord::Base would raise
  # NoMethodError on `acts_as_attachable`.

  include ImportIssuesEngine

  belongs_to :user
  belongs_to :project
  belongs_to :tracker
  belongs_to :template, class_name: 'ImportAction', optional: true

  before_save :check_fields
  before_create :set_default_info
  validate :relation_fields_presence
  validate :tracker_belongs_to_project
  validates :project, :tracker, :user, presence: true

  acts_as_attachable

  attr_accessor :book

  if ActiveRecord::VERSION::MAJOR >= 7
    serialize :fields,            type: Hash,  coder: YAML
    serialize :time_entry_fields, type: Hash,  coder: YAML
    serialize :log,               type: Hash,  coder: YAML
    serialize :field_for_update,  type: Array, coder: YAML
  else
    serialize :fields, Hash
    serialize :time_entry_fields, Hash
    serialize :log, Hash
    serialize :field_for_update, Array
  end

  TIME_ENTRY_FIELDS = %w[spent_on hours comments activity_id users]
  RELATION_TYPES = %w[subtracker relates]

  def available_trackers_for_relation
    project.trackers.where.not(id: tracker_id)
  end

  def custom_fields_for_relation(tracker_id = relation_tracker)
    return [] if tracker_id.nil? || tracker_id.blank?

    tracker_current = project.trackers.find_by(id: self.tracker_id)
    tracker_target  = project.trackers.find_by(id: tracker_id)
    return [] unless tracker_current && tracker_target

    # comunes a ambos trackers
    common_fields = tracker_current.custom_fields & tracker_target.custom_fields

    # filtramos solo los incluidos en el proyecto
    project_fields = project.all_issue_custom_fields & common_fields

    project_fields.sort_by { |c| [c.is_required? ? 0 : 1, c.name] }
  end

  def relation_tracker_name
    return nil if relation_tracker.nil?

    project.trackers.find_by(id: relation_tracker)&.name
  end

  def relation_value_name
    return nil if relation_value.nil?

    custom_fields_for_relation.find { |field| field.id == relation_value.to_i }&.name
  end

  def is_running?
    %w[in_progress validating waiting].include?(status)
  end

  def not_started?
    status == 'not_started'
  end

  def is_validating?
    status == 'validating'
  end

  def is_validated?
    status == 'validated'
  end

  def is_done?
    status == 'done'
  end

  def is_waiting?
    status == 'waiting'
  end

  def has_error?
    (log || {}).any? { |_key, value| value['valid'] == false }
  end

  def issue_fields=(hash)
    self.fields = (hash || {}).to_h.select { |_key, value| value['source'] != 'ignore' }
  end

  def time_entries_fields=(hash)
    self.time_entry_fields = (hash || {}).to_h.select { |_key, value| value['source'] != 'ignore' }
  end

  def headers
    load_book
    book.headers
  end

  def custom_fields
    (project.all_issue_custom_fields & tracker.custom_fields.all).sort_by { |c| [c.is_required? ? 0 : 1, c.name] }
  end

  def core_fields
    core_fields = (Tracker::CORE_FIELDS_ALL +
      (Tracker::CORE_FIELDS & tracker.core_fields)).uniq - %w[project_id tracker_id]

    core_fields << 'status_id'
  end

  def core_fields_mapping_from_redmine
    map = {}
    fields.each do |k, v|
      map[k] = v['value'] if core_fields.include?(k.to_s) && v['source'] == 'redmine'
    end
    map
  end

  def custom_fields_mapping_from_redmine
    map = {}
    allowed_ids = custom_fields.map { |field| field.id.to_s }
    fields.each do |k, v|
      map[k] = v['value'] if allowed_ids.include?(k.to_s) && v['source'] == 'redmine'
    end
    map
  end

  def core_fields_mapping_from_file
    map = {}
    fields.each do |k, v|
      map[k] = v['value'].to_s if core_fields.include?(k.to_s) && v['source'] == 'file'
    end
    map
  end

  def get_core_value(field, row)
    v = row[:value]
    value = row[:value]
    format = row[:format]
    case field
    when 'status_id'
      v = if format == :string
            begin
              IssueStatus.find_by_name(value).id
            rescue StandardError
              1
            end
          else
            begin
              IssueStatus.find_by_id(value).id
            rescue StandardError
              1
            end
          end
    when 'parent_issue_id'
      v = value.to_i
      v = nil if v == 0
    when 'is_private'
      v = !(value.to_i == 0)
    when 'category_id'
      v = if format == :string
            begin
              project.issue_categories.find_by_name(value).id
            rescue StandardError
              -1
            end
          else
            begin
              project.issue_categories.find_by_id(value).id
            rescue StandardError
              -1
            end
          end
    when 'fixed_version_id'
      v = if format == :string
            begin
              Version.find_by_name(value).id
            rescue StandardError
              -1
            end
          else
            begin
              Version.find_by_id(value).id
            rescue StandardError
              -1
            end
          end
    else
      v = value.to_s
    end
    v
  end

  def custom_fields_mapping_from_file
    map = {}
    allowed_ids = custom_fields.map { |field| field.id.to_s }
    fields.each do |k, v|
      map[k] = v['value'] if allowed_ids.include?(k.to_s) && v['source'] == 'file'
    end
    map
  end

  def book_file
    attachments.last
  end

  def template_file
    template.book_file if template
  end

  def check_file
    attachment = attachments.last
    return false unless attachment && ImportIssuesEngine::Book.check_file(attachment.filename)

    ImportIssuesEngine::Book.new.load_file(attachment.diskfile)
  end

  def self.load_templates(project)
    ImportAction.where(is_template: true, project_id: project.id)
  end

  def self.load_in_progress
    ImportAction.where(status: 'in_progress')
  end

  def source_for(field)
    if TIME_ENTRY_FIELDS.include?(field)
      begin
        time_entry_fields[field.to_s]['source']
      rescue StandardError
        'ignore'
      end
    else
      begin
        fields[field.to_s]['source']
      rescue StandardError
        'ignore'
      end
    end
  end

  def value_for(field)
    if TIME_ENTRY_FIELDS.include?(field)
      begin
        time_entry_fields[field.to_s]['value']
      rescue StandardError
        nil
      end
    else
      begin
        fields[field.to_s]['value']
      rescue StandardError
        nil
      end
    end
  end

  def fields_mapping
    fields.each do |k, v|
    end
  end

  def load_row(row)
    load_book if book.nil?
    book.load_row(row)
  end

  def load_or_create_issue(issue_mapping)
    if field_for_update && field_for_update.any?
      issue_scope = Issue.where(project_id: project_id, tracker_id: tracker_id)
      allowed_fields = custom_fields.index_by { |field| field.id.to_s }
      update_fields = field_for_update.map(&:to_s)
      issue = nil
      if update_fields.all? { |custom_field_id| allowed_fields.key?(custom_field_id) }
        update_fields.each do |custom_field_id|
          value = issue_mapping.fetch('custom_field_values', {})[custom_field_id]
          matching_ids = CustomValue.where(customized_type: 'Issue',
                                           custom_field_id: custom_field_id,
                                           value: value.to_s).select(:customized_id)
          issue_scope = issue_scope.where(id: matching_ids)
        end

        issue = issue_scope.first
      end

      if issue
        issue.status_id = 1 if issue.status_id.nil?
        issue.init_journal(user)
        issue.attributes = issue_mapping.except('author_id')
      else
        issue = Issue.new(issue_mapping)
        issue.status_id = 1 if issue.status_id.nil?
      end

    else
      issue = Issue.new(issue_mapping)
      issue.status_id = 1 if issue.status_id.nil?
    end

    issue
  end

  def start_process
    claimed = self.class.where(id: id).where.not(status: %w[waiting in_progress validating])
                        .update_all(status: 'waiting', progress: 0) == 1
    return false unless claimed

    self.status = 'waiting'
    self.progress = 0
    self.log = {}
    update_column(:log, log)
    true
  end

  def save_issues(_simulation = false)
    result = {}
    begin
      load_book if book.nil?
      issue_template = build_issue_template
      custom_fields_formats
      time_entries = []
      update_column(:status, 'in_progress')
      issue = nil

      book.first_data_row.upto(book.last_row) do |index|
        row = load_row(index)
        issue_mapping = build_complete_mapping(row, issue_template)
        issue = load_or_create_issue(issue_mapping)
        time_entries = create_time_entries(row) if has_time_entry?

        # unless simulation
        # Obtenemos la diferencia de attributos
        # end
        # save_issue_with_journal(issue)

        # issue.attributes = issue_mapping

        # preare
        if relation && relation_type == 'subtracker'
          related = related_issue(issue_mapping)
          issue.parent_issue_id = related.id if related
        end

        if omit_registered && !issue.new_record?
          result[index] = build_log_for_row(issue, time_entries, false, true)
        elsif issue.save
          # create_journal(issue)
          save_relation(issue, issue_mapping)

          save_time_entries(time_entries, issue.id)
          result[index] = build_log_for_row(issue, time_entries)
        else
          result[index] = build_log_for_row(issue, time_entries, true)
        end
        update_progress(index)
      end
      save_log(result)
      done!
    rescue StandardError => e
      self.status = 'failed'
      self.progress = 100
      build_process_error(result, e)
      self.log = result
      save!
    end
    Mailer.import_issues_warn_finished(user, self).deliver_later if user
  end

  def build_process_error(result, e)
    result['process'] = { 'errors' => [e.message],
                          'time_entry_errors' => [] }
  end

  def save_time_entries(time_entries, issue_id)
    time_entries.each do |t|
      t.issue_id = issue_id
      t.save!
    end
  end

  def validate_process
    result = {}
    begin
      load_book if book.nil?
      issue_template = build_issue_template
      custom_fields_formats
      time_entries = []
      update_column(:status, 'validating')
      book.first_data_row.upto(book.last_row) do |index|
        row = load_row(index)
        issue_mapping = build_complete_mapping(row, issue_template)
        issue = load_or_create_issue(issue_mapping)
        time_entries = create_time_entries(row) if has_time_entry?

        skipped = omit_registered && !issue.new_record?

        related = related_issue(issue_mapping)

        # puts issue.inspect
        result[index] = build_log_for_row(issue, time_entries, false, skipped, related)
        update_progress(index)
      end
    rescue StandardError => e
      self.status = 'failed'
      self.progress = 100
      build_process_error(result, e)
      save
    end

    save_log(result)
    validated! if status != 'failed'
  end

  def related_issue(issue_mapping)
    return nil if relation_tracker.blank? || relation_value.blank?

    value = issue_mapping['custom_field_values'][relation_value.to_s]

    # Busca issues del proyecto y del tracker con ese valor en un campo personalizado
    project.issues
           .joins(:custom_values)
           .where(tracker_id: relation_tracker)
           .where(custom_values: { custom_field_id: relation_value, value: value })
           .first
  end

  def validated!
    self.status = 'validated'
    save
  end

  def build_log_for_row(issue, time_entries = [], errors = false, skipped = false, related = nil)
    t_result = build_log_for_time_entries(time_entries)
    {
      'valid' => (errors ? false : (issue.valid? && t_result['valid'])),
      'errors' => issue.errors.full_messages,
      'time_entry_errors' => t_result['errors'],
      'new' => issue.new_record?,
      'skipped' => skipped,
      'id' => issue.persisted? ? issue.id : nil,
      'related' => related ? related.id : nil
    }
  end

  def build_log_for_time_entries(time_entries = [])
    result = {
      'valid' => true,
      'errors' => []
    }
    time_entries.each do |te|
      unless te.valid?
        result['valid'] = false
        result['errors'] = (result['errors'] + te.errors.full_messages).flatten.uniq
      end
    end
    result
  end

  def log_is_ok?
    (log || {}).none? { |entry| entry.last['valid'] == false }
  end

  def save_log(result)
    self.log = result
    save
  end

  def done!
    self.status = 'done'
    save
  end

  def required_fields
    %w[subject priority_id status_id] + (project.issue_custom_fields & tracker.custom_fields).select do |cf|
      cf.is_required?
    end.map { |cf| cf.id.to_s }
  end

  def all_required_fields_are_mapped?
    (required_fields - fields.keys).empty?
  end

  def fields_with_format
    fields.each do |field, mapping|
      if field.to_i == 0
        mapping['format'] = 'core'
      else
        cf = CustomField.find_by(id: field.to_i)
        mapping['format'] = cf.nil? ? '' : cf.field_format
      end
    end
    fields
  end

  def total_rows
    load_book if book.nil?
    [book.last_row - book.first_data_row + 1, 0].max
  end

  def num_ok
    log_by_status(:valid).count
  end

  def num_ko
    log_by_status(:not_valid).count
  end

  def num_skipped
    log_by_status(:skipped).count
  end

  def num_relations_found
    log_by_status(:related).count
  end

  def log_by_status(s)
    return {} if log.nil?
    return log.select { |_k, v| v['valid'] == true } if s.to_sym == :valid
    return log.select { |_k, v| v['valid'] == false && v['skipped'] == false } if s.to_sym == :not_valid
    return log.select { |_k, v| v['skipped'] == true } if s.to_sym == :skipped
    return log.select { |_k, v| v['related'].present? } if s.to_sym == :related

    {}
  end

  # private
  def load_book(reload = false)
    return unless reload || book.nil?

    self.book = ImportIssuesEngine::Book.new
    attachment = attachments.last
    raise ImportIssuesEngine::ErrorLoadingFile, 'Spreadsheet attachment is missing' unless attachment

    book.load_file(attachment.diskfile)
  end

  def custom_fields_formats
    @custom_fields_formats = {}
    fields.reject { |k, _v| k.to_i == 0 }.each do |cf, _meta|
      custom_field = CustomField.find_by(id: cf.to_i)
      @custom_fields_formats[cf] = {}
      @custom_fields_formats[cf]['format'] = ''
      if custom_field
        @custom_fields_formats[cf]['format'] = custom_field.field_format
        @custom_fields_formats[cf]['multiple'] = custom_field.multiple
      end
    end
    @custom_fields_formats
  end

  def set_default_info
    self.status = 'not_started'
    self.created_at ||= Time.current
  end

  def check_fields
    allowed_issue_fields = core_fields + custom_fields.map { |field| field.id.to_s }
    self.fields = (fields || {}).select do |key, value|
      allowed_issue_fields.include?(key.to_s) && value['source'] != 'ignore' && value['value'].present?
    end
    self.time_entry_fields = (time_entry_fields || {}).select do |key, value|
      TIME_ENTRY_FIELDS.include?(key.to_s) && value['source'] != 'ignore' && value['value'].present?
    end
    self.field_for_update = Array(field_for_update).map(&:to_s) & custom_fields.map { |field| field.id.to_s }
  end

  def has_time_entry?
    time_entry_fields.any?
  end

  def build_issue_template
    {
      'project_id' => project.id,
      'tracker_id' => tracker.id,
      'author_id' => user_id,
      'custom_field_values' => custom_fields_mapping_from_redmine
    }.merge(core_fields_mapping_from_redmine)
  end

  def create_time_entries(file_row, issue_id = nil)
    time_entries = []
    t = { issue_id: issue_id }
    # puts file_row
    time_entry_fields.each do |time_field, mapping|
      value = (mapping['source'] == 'redmine' ? mapping['value'] : file_row[mapping['value'].to_i][:value])
      value = value.to_f if %w[hours activity_id].include?(time_field)
      value = value.split('|') if time_field.to_sym == :users
      t[time_field.to_sym] = value
    end
    t[:users] = [user_id] unless t.has_key?(:users)
    t.delete(:users).each do |user|
      # puts t
      ttmp = TimeEntry.new(t)
      ttmp.project_id = project_id
      ttmp.user_id = user.to_i
      time_entries << ttmp
    end
    time_entries
  end

  def build_complete_mapping(file_row, issue_template = nil)
    issue_template ||= build_issue_template
    new_issue = issue_template.deep_dup
    tmp = core_fields_mapping_from_file
    tmp.each do |t, v|
      tmp[t] = get_core_value(t, file_row[v.to_i])
    end
    new_issue.merge!(tmp)

    tmp = custom_fields_mapping_from_file
    tmp.each do |t, v|
      tmp[t] = get_value_with_format_from_file(t, v, file_row)
    end
    new_issue['custom_field_values'].merge!(tmp)
    new_issue
  end

  def get_value_with_format_from_file(t, v, file_row)
    formats = @custom_fields_formats || custom_fields_formats
    format = formats[t]['format'] if formats[t]
    format ||= 'string'
    accept_multiple = %w[user version list].include?(format) && formats[t]['multiple']
    value = file_row[v.to_i][:value].to_s

    if format == 'string' && file_row[v.to_i][:format] == :float
      value.to_i.to_s
    elsif format == 'bool'
      value.to_i.to_s
    elsif format == 'int' && file_row[v.to_i][:format] == :float
      value.to_i.to_s
    elsif format == 'list' && file_row[v.to_i][:format] == :float
      value.to_i.to_s
    elsif accept_multiple && file_row[v.to_i][:format] == :string
      value.split('|')
    # puts value
    else
      value.to_s
    end
    # puts "#{file_row[v.to_i][:format]}: #{value}"
  end

  def create_journal(issue)
    return unless @current_journal

    # attributes changes
    if @attributes_before_change
      (Issue.column_names - %w[id root_id lft rgt lock_version created_on updated_on closed_on]).each do |c|
        before = @attributes_before_change[c]
        after = issue.send(c)
        next if before == after || (before.blank? && after.blank?)

        @current_journal.details << JournalDetail.new(property: 'attr',
                                                      prop_key: c,
                                                      old_value: before,
                                                      value: after)
      end
    end
    if @custom_values_before_change
      # custom fields changes
      issue.custom_field_values.each do |c|
        before = @custom_values_before_change[c.custom_field_id]
        after = c.value
        next if before == after || (before.blank? && after.blank?)

        if before.is_a?(Array) || after.is_a?(Array)
          before = [before] unless before.is_a?(Array)
          after = [after] unless after.is_a?(Array)

          # values removed
          (before - after).reject(&:blank?).each do |value|
            @current_journal.details << JournalDetail.new(property: 'cf',
                                                          prop_key: c.custom_field_id,
                                                          old_value: value,
                                                          value: nil)
          end
          # values added
          (after - before).reject(&:blank?).each do |value|
            @current_journal.details << JournalDetail.new(property: 'cf',
                                                          prop_key: c.custom_field_id,
                                                          old_value: nil,
                                                          value: value)
          end
        else
          @current_journal.details << JournalDetail.new(property: 'cf',
                                                        prop_key: c.custom_field_id,
                                                        old_value: before,
                                                        value: after)
        end
      end
    end
    @current_journal.save!
    # reset current journal
    init_journal @current_journal.user, issue, @current_journal.notes
  end

  def init_journal(user, issue, notes = '')
    @current_journal = Journal.new(journalized: issue, user: user, notes: notes)
    @current_journal.notify = false
    @attributes_before_change = issue.attributes.dup
    @custom_values_before_change = {}
    issue.custom_field_values.each { |c| @custom_values_before_change.store c.custom_field_id, c.value }
    @current_journal
  end

  def clone_template
    new_import = dup
    new_import.status = 'not_started'
    new_import.log = {}
    new_import.is_template = false
    new_import.template_id = id
    new_import.user_id = User.current.id
    new_import.created_at = Time.current
    new_import.progress = 0
    new_import
  end

  def fields_for_update_to_s
    CustomField.where(id: field_for_update).pluck(:name).join(', ')
  end

  def relation_fields_presence
    return unless relation
    return unless relation_tracker.blank? || relation_type.blank? || relation_value.blank?

    errors.add(:base, I18n.t(:error_import_relation_fields_required))
  end

  def tracker_belongs_to_project
    return unless project && tracker
    return if project.trackers.exists?(tracker.id)

    errors.add(:tracker, :invalid)
  end

  private

  def update_progress(row_index)
    rows_processed = row_index - book.first_data_row + 1
    update_column(:progress, ((rows_processed.to_f / total_rows) * 100).to_i)
  end

  def save_relation(issue, issue_mapping)
    return unless relation

    related = related_issue(issue_mapping)

    return unless related && relation_type == 'relates'

    r = IssueRelation.new(relation_type: 'relates')
    r.issue_from = related
    r.issue_to = issue
    r.save
  end
end
