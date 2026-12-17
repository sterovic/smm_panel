# CLAUDE.md

Context for working on `smm_panel`, a published Ruby gem: a client for SMM
panel reseller APIs (YTbot, JustAnotherPanel, and any panel using the same
standard API).

- RubyGems: https://rubygems.org/gems/smm_panel
- GitHub: https://github.com/sterovic/smm_panel
- Docs: https://rubydoc.info/gems/smm_panel

The maintainer is new to gem development. When a change touches gem concepts
(gemspec, dependencies, versioning, releasing), briefly explain the why.

This is a **library**, not an app: plain Ruby, no Rails. Every decision should
consider that the code runs inside other people's applications.

## Commands

```bash
bundle exec rake         # specs + RuboCop (what CI runs); must pass before any commit
bundle exec rspec        # specs only; coverage report in coverage/
bundle exec rubocop      # lint
bundle exec rake doc     # YARD docs into doc/
bundle exec yard stats --list-undoc   # must report 100% documented
bin/console              # IRB with the gem; SMM_PANEL=ytbot SMM_PANEL_API_KEY=… to configure
```

Releasing has its own skill: `.claude/skills/release/SKILL.md`.

## Architecture

```
SmmPanel.configure / SmmPanel.configuration   lib/smm_panel.rb, configuration.rb
        │ defaults (panel, api_key, api_keys[panel], timeouts)
        ▼
SmmPanel::Client          client.rb — public entry point; one panel + one key; delegates
        │
        ▼
SmmPanel::Panels::Base    panels/base.rb — the standard API: builds params, parses answers
  ├─ Panels::Ytbot        panels/ytbot.rb — BASE_URL + supports_service_statistics? true
  └─ Panels::JustAnotherPanel   panels/just_another_panel.rb — BASE_URL only
        │                 panels.rb — registry: name (:ytbot, :jap) → class; register for custom panels
        ▼
SmmPanel::Connection      connection.rb — form-encoded POST via net/http, JSON parsing,
                          maps transport failures and {"error": …} answers to gem errors
```

- **Result objects** (`balance.rb`, `service.rb`, `service_statistics.rb`,
  `order_status.rb`, `refill.rb`, `cancellation.rb`, `results.rb`) are written
  as `class Foo < Data.define(...)`, not `Foo = Data.define(...)`, because YARD
  only documents the class form (`Style/DataInheritance` is disabled for this).
  Each has an `@api private` `from_api` constructor.
- **`Coercion`** (`coercion.rb`) turns loose API values into Ruby types and
  returns nil rather than guessing.
- **Errors** are all in `errors.rb`.

## Design decisions (keep them unless the maintainer decides otherwise)

- **No runtime dependencies** beyond `bigdecimal`, which is declared because it
  is a bundled (not default) gem since Ruby 3.4. HTTP is `net/http`, not
  Faraday/HTTParty. Every runtime dependency constrains every app using the gem.
- **Never retry**, not even on timeouts: a repeated `add` would place an order
  twice. Callers decide (e.g. Active Job `retry_on`).
- **Errors say whether the request was delivered:**
  - `ConfigurationError`: no panel, unknown panel or no key; raised before any request.
  - `ConnectionError`: never delivered (DNS, refused, TLS, open timeout); safe to retry.
  - `ResponseError`: delivered, answer unusable (5xx, not JSON, unexpected shape).
  - `TimeoutError < ResponseError`: delivered, no answer in time; outcome unknown.
  - `ApiError`: the panel refused; `message` is the panel's text, `response` its body.

  Don't classify `ApiError` messages into subclasses: panels word them differently.
- **Single-ID calls use the bulk form of each action** (`order_status(1)` sends
  `orders=1`), so each action has one parser. JAP only documents bulk cancel,
  and panels answer single requests in inconsistent shapes. This hasn't been
  verified against the live APIs yet; if a panel misbehaves, look here first.
- **Bulk calls** take 1–100 IDs (`ArgumentError` otherwise; duplicates are sent
  once) and return `{id => result}` with an entry for **every** requested ID.
  A refused ID becomes `Failure`, and so does an ID missing from the answer.
  An item of unexpected shape raises `ResponseError`: a format change should be
  loud.
- **Types:** money is `BigDecimal`, IDs are `Integer`, statuses are symbols
  (`"In progress"` → `:in_progress`, `"Cancelled"` → `:canceled`). `Service` and
  `OrderStatus` keep the panel's hash in `raw`.
- **`include_stats: true` is ignored** by panels without statistics (JAP), so
  the same code runs on any panel and `statistics` is nil. The maintainer chose
  this over raising.
- **API keys:** `config.api_key` belongs to `config.panel` only, so a client for
  another panel never gets sent the wrong panel's key; other panels use
  `config.api_keys[:name]`. Keys never appear in `#inspect` or error messages,
  and there are specs that enforce this.
- **`add_order` params:** `service`, `link` and `quantity` are named; everything
  else is passed through. Arrays are joined with `"\n"`, and a `Date` becomes
  `%d/%m/%Y`.
- Clients have no mutable state and open one HTTP connection per call, so they
  are thread-safe.

## Panel API facts (from the official docs)

Every call is a `POST` of `key`, `action` and params, form-encoded, to one
endpoint. The answers are JSON.

| | YTbot `https://www.ytbot.com/api/v2` | JAP `https://justanotherpanel.com/api/v2` |
|---|---|---|
| Docs | https://www.ytbot.com/api_manual_v2 | https://justanotherpanel.com/api |
| IDs in answers | strings (`"service": "280"`) | numbers (`"service": 1`) |
| Item errors in bulk | `{"order": "2", "error": "…"}` or nested `{"refill": {"error": "…"}}` | nested: `{"order": 2, "refill": {"error": "…"}}` |
| Services extras | `description`, `dripfeed`; `statistics` with `include_stats=1` | none |
| Cancel | single `order` or bulk `orders` | bulk `orders` only |

- Bulk `status` answers are an object keyed by order ID. Bulk `refill`,
  `refill_status` and `cancel` answers are arrays of items.
- Some panels answer errors as `{"error_msg": …, "error_type": …}`;
  `ApiError::ERROR_KEYS` covers both.
- In YTbot statistics, `completed_orders` can be a label ("Less Than 5", "More
  Than 100"), and `drop_rate` is `0` for a measured 0% but `null` for no data.

## Conventions

- **Public API = SemVer contract:** `SmmPanel.configure`/`client`,
  `SmmPanel::Client`, the result and error classes, and
  `Panels.register`/`Panels::Base` for custom panels. Anything `@api private`
  (`Connection`, `Coercion`, `from_api`) may change in any release. A change to
  public behavior needs the right version bump (see the release skill).
- **Every change gets a CHANGELOG entry** under `## [Unreleased]`, in Keep a
  Changelog format.
- **YARD:** every public class, method and attribute stays documented (100%).
  Attributes of the `Data` classes use `@!attribute [r]` tags under the class
  summary.
- **Specs:** RSpec + WebMock, never real network. `stub_panel`
  (`spec/support/panel_request_helpers.rb`) matches the **exact** form body, so
  a spec also proves no unexpected param was sent. Fixtures in
  `spec/fixtures/<panel>/` copy each panel's own format and are kept small.
  Behavior every panel must have lives in
  `spec/support/shared_examples/standard_panel.rb`.
- **Adding a panel:** subclass `Panels::Base` with `BASE_URL`, override only
  what differs, register it in `panels.rb`, add fixtures in its format, add a
  spec running `it_behaves_like "a standard SMM panel"`, and update the README
  and CHANGELOG.
- **Ruby:** `>= 3.3`; CI covers 3.3, 3.4 and 4.0. Support follows Ruby's
  maintained versions; dropping one is a minor (or major) release with a
  changelog note.
- **`spec.files`** in the gemspec ships only `lib/`, README, CHANGELOG and
  LICENSE. Specs, `.claude/` and this file are not packaged.

## Don'ts

- Don't add runtime dependencies or Rails code (no Railtie unless there's a
  real need to hook into Rails).
- Don't add automatic retries.
- Don't run `gem push`, `rake release` or `gem yank`, or create tags, unless the
  maintainer asks. Releases are permanent.
- Don't place real orders (`add_order`) when testing against live APIs; use
  read-only calls (`balance`, `services`, `order_status` of an existing order).
- Never put API keys or RubyGems credentials in commands, files or commits.
  Ask the maintainer to enter them in their own terminal.
