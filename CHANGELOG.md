# Changelog

Notable changes to this module. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow [Semantic Versioning](https://semver.org/).

## Unreleased

## 1.0.0 - 2026-11-30

### Added

- The `azure_arc` class, doing what the Ansible role `libre_devops.azure_arc` does: `present` and `absent`, and `connect => false` to install and lock down the agent without connecting it.
- The repository and Microsoft's signing keys through `libredevops-packages_microsoft_com`, so this module and `libredevops-mde_linux` share one definition on a node.
- The `azure_arc_connection` type: connect and disconnect with a service principal secret, a service principal certificate or an access token, passed in a root-only `--config` file that is deleted after use; a run that fails when a server is connected somewhere else, and `reconnect` to move it.
- The `azure_arc_config` type: the local agent settings (`azcmagent config`), the mode first, each changed only when it differs.
- The `azure_arc` fact, from `azcmagent show`.
- Credentials from Hiera converted to `Sensitive` by the module's own data, whatever the backend.
- Unit tests of the class on every supported system with OpenVox 8 and 9 and Puppet 8, and of the types, providers, function and fact; acceptance tests in containers with OpenVox 8 and 9 agents on AlmaLinux 9, Rocky 10, Debian 13, Ubuntu 24.04 and SLES 15.
