# frozen_string_literal: true

require_relative "lib/smm_panel/version"

Gem::Specification.new do |spec|
  spec.name = "smm_panel"
  spec.version = SmmPanel::VERSION
  spec.authors = ["Senadin Terovic"]
  spec.email = ["senadinterovic96@gmail.com"]

  spec.summary = "A Ruby client for SMM panel APIs: YTbot, JustAnotherPanel and compatible panels."
  spec.description = <<~DESCRIPTION
    One Ruby interface to SMM panel reseller APIs. Check the balance, list services
    (with YTbot's service statistics), place orders, and check, refill and cancel them,
    with typed results, BigDecimal money and an error hierarchy that tells which failures
    are safe to retry. Ships with YTbot and JustAnotherPanel; other panels speaking the
    same API can be added in a few lines. No runtime dependencies beyond the standard library.
  DESCRIPTION
  spec.homepage = "https://github.com/sterovic/smm_panel"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.3"

  spec.metadata["allowed_push_host"] = "https://rubygems.org"
  spec.metadata["source_code_uri"] = spec.homepage
  spec.metadata["changelog_uri"] = "#{spec.homepage}/blob/main/CHANGELOG.md"
  spec.metadata["bug_tracker_uri"] = "#{spec.homepage}/issues"
  spec.metadata["documentation_uri"] = "https://rubydoc.info/gems/smm_panel"
  spec.metadata["rubygems_mfa_required"] = "true"

  spec.files = Dir["lib/**/*.rb", "README.md", "CHANGELOG.md", "LICENSE.txt"]
  spec.require_paths = ["lib"]

  # A bundled (no longer default) gem since Ruby 3.4, so it must be declared.
  spec.add_dependency "bigdecimal", ">= 3.1", "< 5"
end
