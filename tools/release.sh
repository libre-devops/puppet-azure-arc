#!/usr/bin/env bash
#
# Tag a release, signed, and push the tag, which starts the Release workflow. The version must
# be the one in metadata.json, and CHANGELOG.md must have a section for it.
#
# Usage: scripts/release.sh <version>

set -Eeuo pipefail

version="${1:?usage: release.sh <version>}"
[[ "${version}" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "version must be semver, for example 1.0.0" >&2; exit 1; }

metadata="$(ruby -rjson -e 'puts JSON.parse(File.read("metadata.json"))["version"]')"
[[ "${metadata}" == "${version}" ]] || { echo "metadata.json says ${metadata}, not ${version}" >&2; exit 1; }
grep -q "^## ${version} - " CHANGELOG.md || { echo "CHANGELOG.md has no section for ${version}" >&2; exit 1; }

git tag -s "${version}" -m "Release ${version}"
git push origin "${version}"
