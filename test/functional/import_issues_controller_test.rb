# frozen_string_literal: true

require File.expand_path('../test_helper', __dir__)

class ImportIssuesControllerTest < ActionController::TestCase
  fixtures :all

  setup do
    ImportAction.delete_all
    @project = Project.find(1)
    @project.enabled_module_names = (@project.enabled_module_names + ['redmine_import_issues']).uniq
    Role.find(1).add_permission! :manage_issue_imports
    @request.session[:user_id] = 2
  end

  test 'shows the importer to an authorized project member' do
    get :index, params: { project_id: @project.identifier }

    assert_response :success
  end

  test 'requires the project permission' do
    Role.find(1).remove_permission! :manage_issue_imports

    get :index, params: { project_id: @project.identifier }

    assert_response :forbidden
  end

  test 'does not expose an import from another project' do
    other_import = ImportAction.create!(project: Project.find(2), tracker: Tracker.find(1), user: User.find(2))

    assert_raises ActiveRecord::RecordNotFound do
      get :overview, params: { project_id: @project.identifier, id: other_import.id }
    end
  end

  test 'does not let the base import permission delete a template' do
    template = ImportAction.create!(project: @project, tracker: Tracker.find(1), user: User.find(2), is_template: true)

    delete :destroy, params: { project_id: @project.identifier, id: template.id }

    assert_response :forbidden
    assert ImportAction.exists?(template.id)
  end

  test 'allows a template manager to delete a template' do
    Role.find(1).add_permission! :delete_issue_import_templates
    template = ImportAction.create!(project: @project, tracker: Tracker.find(1), user: User.find(2), is_template: true)

    delete :destroy, params: { project_id: @project.identifier, id: template.id }

    assert_redirected_to action: 'index'
    assert_not ImportAction.exists?(template.id)
  end
end
