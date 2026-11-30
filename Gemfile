# The module's test and release tools. Run `just deps` to install them into vendor/bundle.

source ENV['GEM_SOURCE'] || 'https://rubygems.org'

group :test do
  gem 'puppet_metadata', '~> 6.4', require: false
  gem 'voxpupuli-test', '~> 15.0', require: false
end

group :system_tests do
  gem 'voxpupuli-acceptance', '~> 4.4', require: false
end

group :release do
  gem 'puppet-modulebuilder', '~> 2.0', require: false
end

gem 'rake', require: false

# OpenVox by default. PUPPET_GEM_VERSION tests against Perforce's puppet gem instead, whose last
# public release is 8.10.
if ENV['PUPPET_GEM_VERSION']
  gem 'puppet', ENV['PUPPET_GEM_VERSION'], require: false, groups: [:test]
else
  gem 'openvox', ENV.fetch('OPENVOX_GEM_VERSION', ['>= 8.19', '< 10']), require: false, groups: [:test]
end
