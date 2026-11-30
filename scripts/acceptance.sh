#!/usr/bin/env bash
#
# Run the acceptance tests on one system, in a container, with Beaker. Locally it uses podman's
# Docker-compatible socket when Docker is not there; CI runners have Docker.
#
# Usage: scripts/acceptance.sh <platform> [collection]
#   platform    a beaker-hostgenerator system: almalinux9, rocky10, debian13, ubuntu2404, ubuntu2604,
#               sles15 (bundle exec beaker-hostgenerator --list shows them all)
#   collection  the agent's package collection: openvox8 (default) or openvox9

set -Eeuo pipefail

platform="${1:?usage: acceptance.sh <platform> [collection]}"
collection="${2:-openvox8}"

setfile="${platform}-64"

if [[ -z "${DOCKER_HOST:-}" ]] && ! docker info >/dev/null 2>&1; then
  socket="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/podman/podman.sock"
  systemctl --user start podman.socket 2>/dev/null || true
  [[ -S "${socket}" ]] || { echo "no Docker, and no podman socket at ${socket}" >&2; exit 1; }
  export DOCKER_HOST="unix://${socket}"

  # Rootless podman's bridge network needs nftables rules that some kernels, such as WSL's,
  # cannot apply ("netavark: nftables error"), so the container uses pasta, podman's own user
  # mode networking, with SSH published on a local port. Beaker reads these container options
  # from an options file, and they replace its default HostConfig whole.
  options="$(mktemp)"
  trap 'rm -f "${options}"' EXIT
  port="$((20000 + RANDOM % 10000))"
  cat >"${options}" <<OPTIONS
{
  dockeropts: {
    'HostConfig' => {
      'NetworkMode' => 'pasta',
      'PortBindings' => { '22/tcp' => [{ 'HostPort' => '${port}', 'HostIp' => '127.0.0.1' }] },
      'RestartPolicy' => { 'Name' => 'always' },
    },
  },
}
OPTIONS
  export BEAKER_OPTIONS_FILE="${options}"
fi

# A system with a nodeset of its own (spec/acceptance/nodesets) uses it; the rest are generated.
if [[ -f "spec/acceptance/nodesets/${platform}.yml" ]]; then
  export BEAKER_SETFILE="spec/acceptance/nodesets/${platform}.yml"
else
  export BEAKER_SETFILE="${setfile}{hypervisor=docker,hostname=arc-${platform}}"
fi
export BEAKER_PUPPET_COLLECTION="${collection}"
export BEAKER_HYPERVISOR=docker
# The module and the dependencies in .fixtures.yml go into spec/fixtures/modules, which Beaker
# installs on the container; rake beaker does not prepare them itself.
bundle exec rake fixtures:prep
bundle exec rake beaker
