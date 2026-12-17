# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.1.0] - 2026-12-17

### Added

- `SmmPanel.configure` for application-wide defaults: panel, API key, per-panel
  API keys and timeouts.
- `SmmPanel::Client`, bound to one panel and API key, with every default
  overridable per client.
- Panels: YTbot (`:ytbot`) and JustAnotherPanel (`:jap`), plus
  `SmmPanel::Panels.register` for other panels speaking the same API.
- `#balance` and `#services`, with YTbot's per-service statistics through
  `include_stats: true` (ignored by panels without statistics).
- `#add_order` for every order type.
- `#order_status`, `#refill_order`, `#refill_status` and `#cancel_order`, each
  with a bulk version for up to 100 IDs that reports success or failure per ID.
- Immutable result objects with `BigDecimal` money, `Integer` IDs and symbol
  statuses.
- An error hierarchy that tells whether a request was delivered:
  `ConfigurationError`, `ConnectionError`, `ResponseError`, `TimeoutError`,
  `ApiError`.

[Unreleased]: https://github.com/sterovic/smm_panel/compare/v0.1.0...HEAD
[0.1.0]: https://github.com/sterovic/smm_panel/releases/tag/v0.1.0
