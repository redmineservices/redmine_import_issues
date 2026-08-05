# Changelog

All notable changes are documented here. This project follows Semantic
Versioning and Conventional Commits.

## [2.0.0] - 2026-08-05

### Added

- Support for Redmine 5.0, 5.1, 6.0 and 6.1.
- Automated compatibility tests for the supported Redmine versions.
- Public installation, upgrade, contribution and security documentation.

### Changed

- Moved background processing to Redmine's Active Job integration.
- Renamed customer-specific permissions to public plugin permissions.
- Made spreadsheet handling and migration rollback more robust.

### Security

- Enforced Redmine project authorization on every import endpoint.
- Scoped import records and custom fields to their current project.
- Replaced interpolated SQL used for issue matching with parameterized queries.
- Changed state-changing endpoints from GET to POST or PATCH.

[2.0.0]: https://github.com/redmineservices/redmine_import_issues/releases/tag/v2.0.0
