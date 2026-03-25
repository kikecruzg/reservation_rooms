# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Commands

```bash
bin/setup          # Install dependencies and prepare the database
bin/dev            # Start the development server
bin/rails console  # Open Rails console
bin/rails db:prepare   # Create and migrate the database
bin/rails db:reset     # Drop, recreate, and seed the database
bin/rubocop        # Run linter (rubocop-rails-omakase)
bin/brakeman       # Run Rails security vulnerability scanner
bin/bundler-audit  # Audit gems for known vulnerabilities
bin/ci             # Run full CI pipeline (setup + lint + security scans)
```

```bash
bundle exec rspec              # Run all tests
bundle exec rspec spec/path/to/file_spec.rb  # Run a single file
bundle exec rspec spec/path/to/file_spec.rb:42  # Run a single example
```

## Architecture

**API-only Rails 8.1 application** (`config.api_only = true`) for a room reservation system. No views or assets — controllers inherit from `ActionController::API`.

**Database:** PostgreSQL. In production, uses four separate databases:
- Primary (main app data)
- Cache, Queue, Cable — backed by the Solid Stack gems (`solid_cache`, `solid_queue`, `solid_cable`)

**Key infrastructure:**
- Background jobs: Solid Queue (database-backed, no Redis needed)
- Caching: Solid Cache
- WebSockets: Solid Cable
- Deployment: Kamal + Docker (`Dockerfile` and `.kamal/` included)

**Current state:** This is a skeleton — `ApplicationRecord` and `ApplicationController` are the only classes. No domain models, controllers, or routes have been implemented beyond the health check (`GET /up`).

## Code Style

RuboCop is configured via `rubocop-rails-omakase` (enforces Rails Omakase conventions). Run `bin/rubocop` before committing. The CI pipeline also runs linting automatically on PRs and pushes to main.
