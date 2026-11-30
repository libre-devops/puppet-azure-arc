# frozen_string_literal: true

# Unit tests run with rspec-puppet through voxpupuli-test, against the facts facterdb holds for
# every system metadata.json supports.
require 'voxpupuli/test/spec_helper'

RSpec.configure do |c|
  c.facterdb_string_keys = false
  c.mock_with :rspec
end

add_mocked_facts!
