# Loaded by `require "simplecov"` in test/test_helper.rb when COVERAGE is set.
SimpleCov.start "rails" do
  enable_coverage :branch
  # A floor just under today's numbers (69.6% / 47.7%): raise it as coverage grows.
  minimum_coverage line: 68, branch: 46
  add_filter "/test/"
  formatter SimpleCov::Formatter::MultiFormatter.new([
    SimpleCov::Formatter::HTMLFormatter,
    SimpleCov::Formatter::SimpleFormatter
  ])
end
