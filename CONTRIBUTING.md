# Contributing

Bug reports and pull requests are welcome. Please target the `main` branch,
keep changes focused and use Conventional Commits.

Run the plugin tests from a supported Redmine checkout:

```sh
bundle install
bundle exec rake redmine:plugins:migrate RAILS_ENV=test
bundle exec rake redmine:plugins:test NAME=redmine_import_issues RAILS_ENV=test
```

Do not include real project spreadsheets, personal data or credentials in
issues, fixtures or pull requests.
