# Plugin's routes
# See: http://guides.rubyonrails.org/routing.html
Rails.application.routes.draw do
  resources :projects do
    resources :import_issues do
      member do
        get 'prepare'
        get 'overview'
        post 'recover'
        get 'download'
        get 'load_values_for_field'
        get 'load_values_for_time_entry'
        post 'import'
        get 'check_process'
        get 'log'

        post 'validate'

        get 'custom_fields_for_relation'

        patch 'change_file'
        patch 'change_file_recover'
      end
    end
  end

  resources :import_actions, only: [:index]
end
