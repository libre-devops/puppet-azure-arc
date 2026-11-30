# The Vox Pupuli test and acceptance tasks. Run `bundle exec rake -T` to list them; the justfile
# calls the ones CI runs.

begin
  require 'voxpupuli/test/rake'
rescue LoadError
  # Only available with the test group installed.
end

begin
  require 'voxpupuli/acceptance/rake'
rescue LoadError
  # Only available with the system_tests group installed.
end
