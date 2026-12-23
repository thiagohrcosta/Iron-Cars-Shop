# Run using bin/ci. Mirrors the gates in .github/workflows/ci.yml, so a green bin/ci
# means a green pull request (the Docker image and workflow checks run on GitHub only).

CI.run do
  step "Setup", "bin/setup --skip-server"

  step "Style: Ruby", "bin/rubocop"
  step "Zeitwerk: eager load check", "bin/rails zeitwerk:check"

  step "Security: Gem audit", "bin/bundler-audit check --update"
  step "Security: Importmap vulnerability audit", "bin/importmap audit"
  step "Security: Brakeman code analysis", "bin/brakeman --quiet --no-pager --exit-on-warn --exit-on-error"

  step "Tests: Prepare database", "bin/rails db:test:prepare"
  step "Tests: Rails", "bin/rails test"
  step "Tests: System", "bin/rails test:system"
end
