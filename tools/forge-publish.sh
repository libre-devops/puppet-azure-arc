#!/usr/bin/env bash
#
# Publish the release archive in pkg/ to the Puppet Forge, then check the Forge serves it.
# Retries, so a Forge that fails for a moment does not fail the release. A version the Forge
# already has is not an error, so the Release workflow can run again after a partial failure.
#
# Usage: scripts/forge-publish.sh <module> <version>   (needs PUPPET_FORGE_API_KEY)

set -Eeuo pipefail

module="${1:?usage: forge-publish.sh <module> <version>}"
version="${2:?usage: forge-publish.sh <module> <version>}"
: "${PUPPET_FORGE_API_KEY:?forge-publish.sh: PUPPET_FORGE_API_KEY is not set}"
api="${PUPPET_FORGE_API:-https://forgeapi.puppet.com}"
archive="pkg/${module}-${version}.tar.gz"
[[ -f "${archive}" ]] || { echo "${archive} does not exist: run just build" >&2; exit 1; }

released() {
  curl -sSf --retry 5 --retry-all-errors -o /dev/null "${api}/v3/releases/${module}-${version}"
}

if released; then
  echo "${module} ${version} is already on the Forge"
  exit 0
fi

for attempt in 1 2 3 4 5; do
  status="$(curl -sS -o /tmp/forge-publish.$$ -w '%{http_code}' \
    -H "Authorization: Bearer ${PUPPET_FORGE_API_KEY}" \
    -F "file=@${archive}" "${api}/v3/releases" || echo 000)"
  case "${status}" in
    201) echo "published ${module} ${version}"; break ;;
    409) echo "${module} ${version} is already on the Forge"; break ;;
    5??|000|429) echo "the Forge answered ${status}; trying again (${attempt}/5)" >&2; sleep $((attempt * 15)) ;;
    *) echo "the Forge refused the release (${status}):" >&2; cat /tmp/forge-publish.$$ >&2; rm -f /tmp/forge-publish.$$; exit 1 ;;
  esac
  [[ "${attempt}" -lt 5 ]] || { rm -f /tmp/forge-publish.$$; exit 1; }
done
rm -f /tmp/forge-publish.$$

for attempt in 1 2 3 4 5 6; do
  if released; then
    echo "the Forge serves ${module} ${version}: https://forge.puppet.com/modules/${module/-//}/${version}"
    exit 0
  fi
  sleep 20
done
echo "the Forge accepted ${module} ${version} but does not serve it yet" >&2
exit 1
