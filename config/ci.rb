# Run using bin/ci. CI runs the same steps (.github/workflows/ci.yml).

CI.run do
  step "Setup", "bin/setup --skip-server"

  step "Style: RuboCop", "bin/rubocop"
  step "Security: Brakeman code analysis",
       "bin/brakeman --quiet --no-pager --ensure-ignore-notes --exit-on-warn --exit-on-error"
  step "Security: Importmap vulnerability audit", "bin/importmap audit"
  step "Tests: Rails", "bin/rails test"
  step "Tests: Seeds", "env RAILS_ENV=test bin/rails db:seed:replant"
end
