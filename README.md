# SmmPanel

[![Gem Version](https://badge.fury.io/rb/smm_panel.svg?icon=si%3Arubygems)](https://badge.fury.io/rb/smm_panel)
[![CI](https://github.com/sterovic/smm_panel/actions/workflows/main.yml/badge.svg)](https://github.com/sterovic/smm_panel/actions/workflows/main.yml)

A Ruby client for SMM panel reseller APIs: [YTbot](https://www.ytbot.com/api_manual_v2),
[JustAnotherPanel](https://justanotherpanel.com/api), and any panel using the
same standard API. Check your balance, list services, place orders, and check,
refill and cancel them.

Most SMM panels expose the same API: a `POST` to one endpoint (usually ending in
`/api/v2`) with your API key and an action such as `services`, `add` or
`status`, answered in the same JSON format. YTbot and JustAnotherPanel are built
in; any other panel using that API can be added with a three-line subclass (see
[Adding another panel](#adding-another-panel)).

- One interface for every panel; pick the panel in an initializer or per client.
- Typed, immutable results: money as `BigDecimal`, IDs as `Integer`, statuses as symbols.
- Errors that tell you whether a retry is safe.
- Bulk calls (up to 100 IDs) that report success or failure per ID.
- No runtime dependencies beyond Ruby's standard library (`net/http`, `json`, `bigdecimal`).

## Contents

- [Installation](#installation)
- [Configuration](#configuration)
- [Choosing a panel](#choosing-a-panel)
- [Usage](#usage): [balance](#balance), [services](#services), [orders](#placing-orders),
  [order status](#order-status), [refills](#refills), [cancellation](#cancellation)
- [Error handling](#error-handling)
- [Adding another panel](#adding-another-panel)
- [Testing code that uses SmmPanel](#testing-code-that-uses-smmpanel)
- [Versioning](#versioning) · [Development](#development) · [License](#license)

## Installation

Add it to your Gemfile:

```ruby
gem "smm_panel", "~> 0.1.0"
```

and run `bundle install`. SmmPanel needs Ruby 3.3 or newer.

## Configuration

Set the defaults once at boot. In a Rails app, in `config/initializers/smm_panel.rb`:

```ruby
SmmPanel.configure do |config|
  config.panel = :ytbot                              # the panel clients use by default
  config.api_key = ENV.fetch("YTBOT_API_KEY")        # the key for that panel

  config.api_keys[:jap] = ENV.fetch("JAP_API_KEY")   # optional: keys for other panels

  config.open_timeout = 5                            # seconds to connect (default 5)
  config.read_timeout = 30                           # seconds to wait for an answer (default 30)
end
```

`config.api_key` belongs to `config.panel` only. A client for another panel uses
the key in `config.api_keys` for that panel, or the one you pass it. SmmPanel
never sends one panel's key to another panel.

Keep API keys out of source control: read them from the environment or from
Rails credentials (`Rails.application.credentials.dig(:ytbot, :api_key)`).
The client, connection and configuration hide keys in `#inspect`, and error
messages never include them.

## Choosing a panel

`SmmPanel::Client.new` (or its shorthand `SmmPanel.client`) uses the configured
defaults. Any of them can be overridden per client, so an app can switch
panels at runtime:

```ruby
client = SmmPanel::Client.new                                   # configured panel and key
jap    = SmmPanel::Client.new(panel: :jap)                      # key from config.api_keys[:jap]
other  = SmmPanel::Client.new(panel: :jap, api_key: account.api_key, read_timeout: 60)

# e.g. a supplier stored in the database
SmmPanel.client(panel: supplier.panel, api_key: supplier.api_key)
```

Built-in panels: `:ytbot` and `:jap`. `SmmPanel::Panels.names` lists every
registered panel.

A client is bound to one panel and key, has no mutable state, and opens a new
HTTP connection per call. Share it between threads freely.

A missing panel, an unknown panel or a missing key raises
`SmmPanel::ConfigurationError` when the client is built, before any request.

## Usage

### Balance

```ruby
balance = client.balance
balance.amount   # => 0.10084292e3 (BigDecimal("100.84292"))
balance.currency # => "USD"
```

### Services

```ruby
services = client.services
service = services.first

service.id          # => 1
service.name        # => "Followers"
service.type        # => "Default" (decides which order parameters it needs)
service.category    # => "Instagram Followers"
service.rate        # => 0.9e0 (BigDecimal, the price per 1,000 units)
service.min         # => 50
service.max         # => 10000
service.refill?     # => true
service.cancel?     # => false
service.dripfeed?   # => true
service.description # => "..." (nil when the panel sends none, as JAP does)
service.raw         # => the service hash exactly as the panel sent it
```

#### Service statistics (YTbot)

YTbot can report how each service has been performing. Ask for it with
`include_stats: true`:

```ruby
service = client.services(include_stats: true).first
stats = service.statistics

stats.available?             # => true
stats.performance            # => 87 (YTbot's overall score)
stats.uptime                 # => 99.5 (%)
stats.advanced_drop_tracking # => false

stats.week.completed_orders  # => 42, or a label such as "Less Than 5" / "More Than 100"
stats.week.estimated_start   # => 1800 (seconds)
stats.week.eta_percent       # => 93.2
stats.week.drop_rate         # => 0.0 (a measured 0%; nil means no data)
stats.week.speed_ranges      # => [#<data SmmPanel::ServiceStatistics::SpeedRange quantity_min=50, quantity_max=1000, speed_per_day=5000>, ...]
# Also stats.day (last 24 hours) and stats.month (last 30 days).
```

Panels without statistics (JAP) ignore the option and return services whose
`statistics` is `nil`. That way the same code runs against any panel. Check
`client.supports_service_statistics?` if you need to know which kind you have.

### Placing orders

`add_order` returns the new order's ID. `service`, `link` and `quantity` are
named arguments. The other parameters depend on the service's `type`. Arrays
are sent one item per line and a `Date` as day/month/year, which is what panels
expect.

```ruby
order_id = client.add_order(service: 1, link: "https://instagram.com/p/abc", quantity: 1000)
# => 23501
```

| Service type             | Parameters besides `service:`                                                    |
|--------------------------|----------------------------------------------------------------------------------|
| Default                  | `link:`, `quantity:`, optional `runs:` and `interval:` (minutes) for drip-feed  |
| Package                  | `link:`                                                                          |
| Custom Comments          | `link:`, `comments:` (array)                                                     |
| Mentions with Hashtags   | `link:`, `quantity:`, `usernames:` (array), `hashtags:` (array)                  |
| Comment Likes            | `link:`, `quantity:`, `username:` (the comment's author)                         |
| Poll                     | `link:`, `quantity:`, `answer_number:`                                           |
| Subscriptions (JAP)      | `username:`, `min:`, `max:`, `delay:`, optional `posts:`, `old_posts:`, `expiry:` (a `Date`) |

JAP has more types (SEO, Web Traffic, Mentions Custom List, Invites from
Groups...). Pass their parameters by the names in
[its documentation](https://justanotherpanel.com/api):

```ruby
client.add_order(service: 7, link: "https://instagram.com/p/abc", comments: ["Nice!", "Love it"])
client.add_order(service: 12, link: "https://youtube.com/watch?v=x", quantity: 5000, runs: 5, interval: 60)
client.add_order(service: 30, username: "someone", min: 100, max: 200, delay: 0, expiry: Date.new(2027, 3, 5))
```

> **Placing an order spends money and is never retried.** After a
> `SmmPanel::ResponseError` or `SmmPanel::TimeoutError` the order may or may not
> exist. See [Error handling](#error-handling).

### Order status

```ruby
status = client.order_status(23501)
status.status      # => :partial (:pending, :in_progress, :processing, :completed, :partial, :canceled)
status.charge      # => 0.27819e0 (BigDecimal)
status.start_count # => 3572
status.remains     # => 157
status.currency    # => "USD"
status.partial?    # => true; also pending?, in_progress?, processing?, completed?, canceled?
status.finished?   # => true once completed, partial or canceled
```

A status label SmmPanel does not know is converted the same way ("On hold"
becomes `:on_hold`); the original text stays in `status.raw["status"]`.

#### Many orders at once

Every single-ID method has a bulk version that takes up to 100 IDs in one
request. Bulk methods return a hash with one entry for **every** requested ID.
Each value is either the result or a `SmmPanel::Failure` for an ID the panel
refused, so one bad ID does not fail the rest:

```ruby
results = client.order_statuses([1, 10, 100])
# => { 1 => #<data SmmPanel::OrderStatus ...>,
#      10 => #<data SmmPanel::Failure id=10, message="Incorrect order ID">,
#      100 => #<data SmmPanel::OrderStatus ...> }

results.each do |order_id, result|
  if result.success?
    puts "#{order_id}: #{result.status}"
  else
    warn "#{order_id}: #{result.message}"
  end
end
```

| Single                       | Bulk                          | Result                   |
|------------------------------|-------------------------------|--------------------------|
| `order_status(order_id)`     | `order_statuses(order_ids)`   | `SmmPanel::OrderStatus`  |
| `refill_order(order_id)`     | `refill_orders(order_ids)`    | `SmmPanel::Refill`       |
| `refill_status(refill_id)`   | `refill_statuses(refill_ids)` | `SmmPanel::RefillStatus` |
| `cancel_order(order_id)`     | `cancel_orders(order_ids)`    | `SmmPanel::Cancellation` |

Single-ID methods raise `SmmPanel::ApiError` with the panel's message where a
bulk method would return a `Failure`. Bulk methods raise `ArgumentError` for an
empty list or more than 100 IDs. Duplicate IDs are sent once.

### Refills

```ruby
refill = client.refill_order(23501)
refill.refill_id # => 987

client.refill_status(987).status # => :completed (or :pending, :awaiting, :in_progress, :rejected...)
```

Panels refuse refills that are not allowed yet or any more ("Refill days are
over", "The order is not completed"). The single-ID method raises an
`ApiError` with that message; the bulk method returns a `Failure`.

### Cancellation

```ruby
cancellation = client.cancel_order(23501)
cancellation.cancel_id # => 654
```

The panel accepting a cancellation request does not mean the order is canceled
or refunded. Poll `order_status` until it reports `:canceled` (or `:partial`).

## Error handling

Every error inherits from `SmmPanel::Error`. Which one you get tells you what
happened to the request:

| Error                          | What happened                                                         | Retry?                                                  |
|--------------------------------|-----------------------------------------------------------------------|---------------------------------------------------------|
| `SmmPanel::ConfigurationError` | No panel, unknown panel or no API key. Raised before any request.    | No: fix the configuration.                              |
| `SmmPanel::ConnectionError`    | The panel could not be reached (DNS, refused, TLS, connect timeout). The request was **never delivered**. | Yes, always safe.          |
| `SmmPanel::ResponseError`      | The request was delivered but the answer was unusable (HTTP 5xx, not JSON, unexpected shape). | Reads: yes. `add_order`: only after checking the order was not placed. |
| `SmmPanel::TimeoutError`       | A `ResponseError`: the request was sent but no answer came in time.  | Same as `ResponseError`.                                |
| `SmmPanel::ApiError`           | The panel refused: invalid key, not enough funds, incorrect order ID... `#message` is the panel's text, `#response` its full answer. | Usually not: the same request gets the same answer. |

Panels word their errors differently ("Incorrect order ID", "Not enough funds
on balance"...), so SmmPanel does not try to classify `ApiError` messages.

SmmPanel never retries by itself. In a Rails app, let Active Job do it:

```ruby
class SyncOrderStatusJob < ApplicationJob
  retry_on SmmPanel::ConnectionError, SmmPanel::ResponseError, wait: :polynomially_longer, attempts: 5

  def perform(order)
    status = SmmPanel.client(panel: order.panel).order_status(order.external_id)
    order.update!(status: status.status, remains: status.remains)
  end
end
```

Placing orders needs more care: retry on `ConnectionError` only. After a
`ResponseError`, mark the order for review rather than placing it again.

## Adding another panel

Most SMM panels speak this same API. To add one, subclass
`SmmPanel::Panels::Base` with its endpoint and register it at boot:

```ruby
class MyPanel < SmmPanel::Panels::Base
  BASE_URL = "https://mypanel.example/api/v2"
end

SmmPanel::Panels.register(:my_panel, MyPanel)

SmmPanel::Client.new(panel: :my_panel, api_key: "...")
```

Override a method of `Panels::Base` if the panel differs somewhere. If it is a
widely used panel, consider contributing it to the gem.

## Testing code that uses SmmPanel

SmmPanel uses `Net::HTTP`, so you can stub panels at the HTTP boundary with
[WebMock](https://github.com/bblimke/webmock). Every call is a form-encoded
POST to the panel's endpoint:

```ruby
stub_request(:post, SmmPanel::Panels::Ytbot.base_url)
  .with(body: { key: "test-key", action: "balance" })
  .to_return(body: { balance: "12.50", currency: "USD" }.to_json)

SmmPanel::Client.new(panel: :ytbot, api_key: "test-key").balance.amount # => 0.125e2
```

Call `SmmPanel.reset_configuration!` between tests that change the global
configuration.

## Versioning

SmmPanel follows [Semantic Versioning](https://semver.org). The public API is
everything documented here and in the API docs (`bundle exec rake doc`):
`SmmPanel.configure`, `SmmPanel::Client`, the result classes, the error classes
and `SmmPanel::Panels.register` / `SmmPanel::Panels::Base` for custom panels.
Anything marked `@api private` (`Connection`, `Coercion`, the `from_api`
constructors) can change in any release.

Before 1.0, a minor release (0.x.0) may contain breaking changes, which the
[changelog](CHANGELOG.md) will spell out. Patch releases (0.1.x) never break.
That's why the install line pins `"~> 0.1.0"`: Bundler then updates to new
patch releases only, and moving to 0.2 is a deliberate change to your Gemfile.

Supported Ruby versions are the ones still maintained upstream (currently
3.3, 3.4 and 4.0). Dropping one is announced in the changelog and only happens
in a minor or major release.

## Development

```bash
bin/setup                # install dependencies
bundle exec rake         # run the specs and RuboCop
bundle exec rspec        # just the specs (writes a coverage report to coverage/)
bundle exec rake doc     # build the API docs into doc/
bin/console              # an IRB session with the gem loaded
```

The specs never touch the network: panels are stubbed with WebMock, using
small fixtures in `spec/fixtures/<panel>/` that copy each panel's response
format. Behavior every panel must have is in the shared examples in
`spec/support/shared_examples/standard_panel.rb`. A new panel should pass them
with its own fixtures.

### Releasing

1. Update `SmmPanel::VERSION` in `lib/smm_panel/version.rb`.
2. Move the "Unreleased" entries in `CHANGELOG.md` under the new version and date.
3. Commit, then run `bundle exec rake release`. It builds the gem, tags
   `vX.Y.Z`, pushes the tag and publishes to RubyGems.org (multi-factor
   authentication is required).

## License

Released under the [MIT License](LICENSE.txt).
