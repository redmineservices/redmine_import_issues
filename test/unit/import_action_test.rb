# frozen_string_literal: true

require File.expand_path('../test_helper', __dir__)

class ImportActionTest < ActiveSupport::TestCase
  fixtures :all

  setup do
    ImportAction.delete_all
    @import = ImportAction.new(project: Project.find(1), tracker: Tracker.find(1), user: User.find(2))
  end

  test 'removes ignored and empty field mappings' do
    @import.fields = {
      'subject' => { 'source' => 'file', 'value' => '1' },
      'description' => { 'source' => 'ignore', 'value' => '2' },
      'priority_id' => { 'source' => 'redmine', 'value' => '' },
      'project_id' => { 'source' => 'redmine', 'value' => '2' }
    }
    @import.time_entry_fields = nil

    @import.save!

    assert_equal ['subject'], @import.fields.keys
    assert_equal({}, @import.time_entry_fields)
  end

  test 'does not mutate the mapping template between spreadsheet rows' do
    @import.fields = { 'subject' => { 'source' => 'file', 'value' => '1' } }
    template = @import.build_issue_template

    first = @import.build_complete_mapping({ 1 => { value: 'First', format: :string } }, template)
    second = @import.build_complete_mapping({ 1 => { value: 'Second', format: :string } }, template)

    assert_equal 'First', first['subject']
    assert_equal 'Second', second['subject']
    assert_nil template['subject']
  end

  test 'accepts supported spreadsheet extensions case insensitively' do
    assert defined?(Roo::Excel)
    assert defined?(Roo::Excelx)
    assert defined?(Roo::OpenOffice)
    assert ImportIssuesEngine::Book.check_file('issues.XLSX')
    assert ImportIssuesEngine::Book.check_file('issues.ods')
    assert_not ImportIssuesEngine::Book.check_file('issues.csv')
    assert_not ImportIssuesEngine::Book.check_file('issues.xlsx.exe')
  end

  test 'opens each supported spreadsheet with the matching reader' do
    sheet = stub('spreadsheet')
    Roo::Excel.expects(:new).with('issues.xls').returns(sheet)
    Roo::Excelx.expects(:new).with('issues.xlsx').returns(sheet)
    Roo::OpenOffice.expects(:new).with('issues.ods').returns(sheet)

    %w[issues.xls issues.xlsx issues.ods].each do |filename|
      book = ImportIssuesEngine::Book.new
      assert book.load_file(filename)
      assert_same sheet, book.file
    end
  end

  test 'rejects unsupported files before opening them' do
    error = assert_raises ImportIssuesEngine::ErrorLoadingFile do
      ImportIssuesEngine::Book.new.load_file('issues.csv')
    end

    assert_match 'Unsupported spreadsheet format', error.message
  end

  test 'requires all relation settings when relations are enabled' do
    @import.relation = true

    assert_not @import.valid?
    assert @import.errors[:base].any?
  end

  test 'claims an import only once' do
    @import.save!

    assert @import.start_process
    assert_not @import.start_process
  end
end
