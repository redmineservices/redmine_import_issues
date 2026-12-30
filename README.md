# Redmine Import Issues

[![Tests](https://github.com/redmineservices/redmine_import_issues/actions/workflows/test.yml/badge.svg?branch=main)](https://github.com/redmineservices/redmine_import_issues/actions/workflows/test.yml)
[![Release](https://img.shields.io/github/v/release/redmineservices/redmine_import_issues)](https://github.com/redmineservices/redmine_import_issues/releases/latest)
![Redmine](https://img.shields.io/badge/Redmine-5.x%20%7C%206.x-B32024)
![Ruby](https://img.shields.io/badge/Ruby-3.1--3.3-CC342D?logo=ruby&logoColor=white)
[![License](https://img.shields.io/github/license/redmineservices/redmine_import_issues)](LICENSE)

Import issues and optional time entries into a Redmine project from XLS,
XLSX or ODS spreadsheets. The plugin provides reusable mapping templates,
validation before import, updates keyed by custom fields and an import log.

## Compatibility

| Plugin | Redmine | Rails |
| --- | --- | --- |
| 2.0.x | 5.0.x, 5.1.x | 6.1 |
| 2.0.x | 6.0.x, 6.1.x | 7.2 |

The CI matrix covers Redmine 5.0.14, 5.1.13, 6.0.10 and 6.1.3. Redmine 5.x
is supported by this plugin even though it is no longer maintained upstream.

## Installation

From the Redmine directory:

```sh
cd plugins
git clone https://github.com/redmineservices/redmine_import_issues.git
cd ..
bundle install
bundle exec rake redmine:plugins:migrate NAME=redmine_import_issues RAILS_ENV=production
```

Restart Redmine, enable **Import issues** in each project's modules and grant
the **Import issues** permission to the appropriate roles.

## Upgrade from 1.x

Back up the database and uploaded files, replace the plugin files, then run
`bundle install` and the migration command shown above. Version 2.0 migrates
the historical permission names automatically.

## Usage

1. Open a project and select **Import issues**.
2. Select the destination tracker and upload an XLS, XLSX or ODS file.
3. Map spreadsheet columns or fixed Redmine values to issue fields.
4. Validate the rows and review the log.
5. Start the import when validation succeeds.

Imports run through Redmine's Active Job adapter. Configure a persistent
adapter for production if jobs should run outside the web process.

## Uninstallation

Back up the database, then run:

```sh
bundle exec rake redmine:plugins:migrate NAME=redmine_import_issues VERSION=0 RAILS_ENV=production
```

Remove the plugin directory and restart Redmine.

## Development

See [CONTRIBUTING.md](CONTRIBUTING.md). Please report security issues according
to [SECURITY.md](SECURITY.md).

## License

Copyright © 2013-2026 Redmine Services.

This project is licensed under the GNU General Public License v3.0 or later.
See [LICENSE](LICENSE).


## Redmine Services

[View the screenshot and usage example](https://www.redmineservices.com/en/plugins/import-issues.html). For help with preparing an import and validating field mappings, [contact Redmine Services](https://www.redmineservices.com/en/plugins/import-issues.html#contact).
