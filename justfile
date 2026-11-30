# Libre DevOps Puppet module libredevops-azure_arc. Run `just` to list the recipes.
#
# CI runs these same recipes, so a local run shows what CI will do. You need Ruby 3.2 or later
# with its development headers and bundler, uv (for zizmor) and, for the acceptance tests, podman
# or Docker. Install just with `uv tool install rust-just` or `brew install just`.

set shell := ["bash", "-euo", "pipefail", "-c"]

module := "libredevops-azure_arc"

# zizmor, the GitHub Actions linter, run through uv.
zizmor_version := "1.32.0"

# List the recipes.
default:
    @just --list

# Install the test and release gems into vendor/bundle. PUPPET_GEM_VERSION='~> 8.10' installs
# Perforce's puppet gem instead of OpenVox, OPENVOX_GEM_VERSION='~> 8.0' a given OpenVox.
deps:
    bundle config set --local path vendor/bundle
    bundle install --retry 3

# Syntax, puppet-lint, metadata, RuboCop, the reference docs and the workflows.
lint: deps
    bundle exec rake syntax lint metadata_lint rubocop strings:validate:reference check
    uvx --from 'zizmor=={{ zizmor_version }}' zizmor --offline .github/workflows

# The unit tests (rspec-puppet), on every system metadata.json supports.
unit: deps
    bundle exec rake spec

# The acceptance tests on one system, in a container with a real OpenVox agent: just acceptance ubuntu2404
# Systems are beaker-hostgenerator names (almalinux9, rocky10, debian13, ubuntu2404, sles15); COLLECTION
# picks the agent (openvox8, openvox9).
acceptance platform collection="openvox8": deps
    tools/acceptance.sh '{{ platform }}' '{{ collection }}'

# Write REFERENCE.md from the manifests' documentation.
reference: deps
    bundle exec rake strings:generate:reference

# Scan the full git history for secrets (needs gitleaks on PATH).
secrets:
    gitleaks git --redact --verbose .

# Build the module's release archive into pkg/.
build: deps
    rm -rf pkg && mkdir pkg
    bundle exec ruby -e 'require "puppet/modulebuilder"; puts Puppet::Modulebuilder::Builder.new(Dir.pwd, File.expand_path("pkg"), nil).build'

# Tag a release and push the tag. CI then publishes it to the Forge: just release 1.0.0
release version:
    tools/release.sh '{{ version }}'

# Publish a release archive to the Puppet Forge (needs PUPPET_FORGE_API_KEY): just publish 1.0.0
publish version: build
    tools/forge-publish.sh '{{ module }}' '{{ version }}'
