---
name: release
description: Release a new version of the smm_panel gem to RubyGems.org and GitHub. Use when the maintainer wants to release, publish, bump the version, cut a release, or push the gem, or asks what version the next release should be.
---

# Releasing smm_panel

Releases are **permanent**: a version number can never be reused, even after
`gem yank`. Do the preparation yourself. The maintainer runs the publishing
commands, because they need an MFA code; don't run `rake release` or `gem push`
yourself unless explicitly asked.

## 1. Choose the version (SemVer)

Read `## [Unreleased]` in `CHANGELOG.md` and the commits since the last tag
(`git log $(git describe --tags --abbrev=0)..HEAD --oneline`).

- **Patch** (0.1.0 → 0.1.1): bug fixes only.
- **Minor** (0.1.x → 0.2.0): new features. Before 1.0, also anything breaking.
- **Major** (→ 1.0.0, then 2.0.0…): breaking changes once at 1.0+. 1.0.0 means
  the API is declared stable; that's the maintainer's call.

Breaking means a change to the public API (see CLAUDE.md "Conventions"):
renamed or removed methods, changed return types or error classes, a dropped
Ruby version. Changes to `@api private` code are not breaking. Propose the
version with a one-line reason and let the maintainer confirm.

## 2. Prepare (you can do this)

1. `bundle exec rake` passes, and `bundle exec yard stats --list-undoc` reports
   100%.
2. Bump `VERSION` in `lib/smm_panel/version.rb`, then run `bundle install` so
   `Gemfile.lock` picks up the new version.
3. In `CHANGELOG.md`:
   - move the Unreleased entries under `## [X.Y.Z] - YYYY-MM-DD` (today's date)
     and leave an empty `## [Unreleased]`;
   - update the links at the bottom: `[Unreleased]` compares `vX.Y.Z...HEAD`,
     and add `[X.Y.Z]: https://github.com/sterovic/smm_panel/compare/vPREV...vX.Y.Z`.
4. For a new minor version, update the README install line to `"~> X.Y.0"`.
   The patch-level constraint is deliberate, because minors may break before
   1.0.
5. Check the package contents:
   ```bash
   gem build smm_panel.gemspec && gem spec smm_panel-X.Y.Z.gem files && rm smm_panel-X.Y.Z.gem
   ```
   It must list only `lib/`, README, CHANGELOG and LICENSE.
6. Commit ("Release X.Y.Z"), push, and check that GitHub Actions is green on
   every Ruby in the matrix:
   https://github.com/sterovic/smm_panel/actions
7. If the change touches request or response handling, suggest the maintainer
   tries read-only calls against the real APIs first:
   `SMM_PANEL=ytbot SMM_PANEL_API_KEY=… bin/console`, then `SmmPanel.client.balance`,
   `.services`, and `.order_status(existing_id)`. Never `add_order`.

## 3. Publish (the maintainer runs this in their own terminal)

```bash
bundle exec rake release
```

This builds `pkg/smm_panel-X.Y.Z.gem`, tags `vX.Y.Z`, pushes the commit and
tag, then runs `gem push`, which asks for the MFA code.

Then verify. RubyGems' info API can return "not found" for a few minutes after
a push, so check with a real install into a scratch directory:

```bash
gem install smm_panel -v X.Y.Z --install-dir <scratch dir> --no-document
GEM_HOME=<scratch dir> GEM_PATH=<scratch dir> ruby -e 'require "smm_panel"; puts SmmPanel::VERSION'
```

## 4. GitHub release

The `gh` CLI is not installed. So far the maintainer has created releases by
hand at https://github.com/sterovic/smm_panel/releases/new using the existing
tag `vX.Y.Z` (no pre-release; "latest" ticked).

Write the release notes to a file and put them on the clipboard
(`pbcopy < file`). **Never paste markdown with nested code fences into chat for
copying**: the terminal renders it, and the copied text loses its fences,
headings and inline code (this broke the v0.1.0 notes once). Notes template:

````markdown
<one-line summary of the release>

```ruby
gem "smm_panel", "~> X.Y.0"
```

### Added / ### Changed / ### Fixed
<the version's CHANGELOG entries>

**RubyGems:** https://rubygems.org/gems/smm_panel · **Docs:** https://rubydoc.info/gems/smm_panel
````

After the maintainer publishes it, verify through the public API (no auth
needed). The API may serve a cached copy for a minute, so recheck before
reporting a problem:

```bash
curl -s https://api.github.com/repos/sterovic/smm_panel/releases/tags/vX.Y.Z
```

Also open https://rubydoc.info/gems/smm_panel once to trigger the docs build.

## Troubleshooting (seen before)

- **`rake release` tagged and pushed, but the gem isn't on RubyGems:** the
  `gem push` step failed. Don't rerun `rake release`, because the tag already
  exists. Retry only the push:
  `gem push pkg/smm_panel-X.Y.Z.gem --otp <code>`.
- **"This API key cannot perform the specified action on this gem"**: the API
  key lacks the **Push rubygem** scope. `gem signin` defaults every scope to
  "no". Fix: create a key with Push rubygem on rubygems.org (Settings → API
  keys) or run `gem signout && gem signin` and answer `y` to `push_rubygem`.
- **Credentials location:** newer RubyGems keeps them in
  `~/.local/share/gem/credentials`, not `~/.gem/credentials`. Check the file
  exists, but never print its contents.
- **MFA:** the gemspec sets `rubygems_mfa_required`, so the account needs MFA at
  "UI and API" level, and every push needs a fresh code (`--otp`).
- **Secrets in the transcript:** if the maintainer runs a command containing a
  key with `!`, it ends up in the conversation. Point that out and recommend
  rotating the key.
- **A broken release:** `gem yank smm_panel -v X.Y.Z` hides it, but the number
  is gone for good. Ship the fix as the next patch version.

## Possible improvement

Trusted Publishing (RubyGems.org + GitHub Actions OIDC) would let a pushed tag
publish the gem with no API key on the laptop. It's not set up yet; suggest it
when the maintainer is comfortable with the manual flow.
