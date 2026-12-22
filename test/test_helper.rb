ENV["RAILS_ENV"] ||= "test"
require "simplecov" if ENV["COVERAGE"]
require_relative "../config/environment"
require "rails/test_help"
require "minitest/mock"
require_relative "test_helpers/records_test_helper"
require_relative "test_helpers/kinko_test_helper"

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    if ENV["COVERAGE"]
      # Each worker writes its own result; SimpleCov merges them when the run ends.
      parallelize_setup { |worker| SimpleCov.command_name "#{SimpleCov.command_name}-#{worker}" }
      parallelize_teardown { SimpleCov.result }
    end

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    include RecordsTestHelper
    include KinkoTestHelper

    # Add more helper methods to be used by all tests here...
  end
end
