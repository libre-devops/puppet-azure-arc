<div align="center">
  <a href="https://libredevops.org">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://libredevops.org/assets/libre-devops-white.png">
      <img alt="Libre DevOps" src="https://libredevops.org/assets/libre-devops-black.png" width="300">
    </picture>
  </a>
</div>

# Puppet module: Azure Arc for Linux servers

Installs and locks down the Azure Connected Machine agent (`azcmagent`) on Linux servers, connects them to Azure Arc and disconnects them, from Microsoft's signed packages.microsoft.com repository, for OpenVox and Puppet. The agent signs in on the server itself, so nothing is needed on the Puppet server beyond the module. It does what [`libre_devops.azure_arc`](https://github.com/libre-devops/ansible-role-azure-arc) does for Ansible.

[![CI](https://github.com/libre-devops/puppet-azure-arc/actions/workflows/ci.yml/badge.svg)](https://github.com/libre-devops/puppet-azure-arc/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/libre-devops/puppet-azure-arc?sort=semver&label=release)](https://github.com/libre-devops/puppet-azure-arc/releases/latest)
[![Forge](https://img.shields.io/puppetforge/v/libredevops/azure_arc?label=forge)](https://forge.puppet.com/modules/libredevops/azure_arc)
[![Licence](https://img.shields.io/github/license/libre-devops/puppet-azure-arc)](./LICENSE)

---

## What it does

| `ensure` | What happens |
|---|---|
| `present` (default) | Adds the packages.microsoft.com repository and Microsoft's signing keys, installs `azcmagent`, applies the local agent settings you give, and connects the server to the subscription and resource group in its parameters. A server already connected there is left alone. |
| `present` with `connect => false` | The same, without connecting. Use it to lock the agent down before anyone can connect it, or in a golden image. |
| `absent` | Disconnects the server, which deletes its Azure resource (or only resets the agent, with `disconnect_local_only`), then removes the agent. |

Each server's target (tenant, subscription, resource group, region and the rest) is class data, so Hiera's hierarchy onboards servers to as many subscriptions and resource groups as it describes. See [Onboarding targets](#onboarding-targets).

| Part | What it is |
|---|---|
| `azure_arc` | The class you declare. |
| `azure_arc_connection` | A type for where the agent connects the server: `azcmagent show` to read, `connect` and `disconnect` to change. |
| `azure_arc_config` | A type for one local agent setting: `azcmagent config list` to read, `set` and `clear` to change. |
| `azure_arc` fact | What `azcmagent show` reports: status, agent version and the connection, such as `azure_arc.resource_id`. |

## Requirements

| What | Detail |
|---|---|
| Agent | OpenVox 8 or 9, or Puppet 8. |
| Modules | [`libredevops-packages_microsoft_com`](https://github.com/libre-devops/puppet-packages-microsoft-com), for the repository. |
| Nodes | A [supported system](#supported-systems) with systemd. No Python, unlike Ansible, so RHEL 8 and SLES 15 need nothing extra. |
| Where | Servers outside Azure. Microsoft does not support Azure Arc on Azure VMs, Azure Stack Hub or Azure Stack Edge, except to [evaluate it on an Azure VM](https://learn.microsoft.com/en-us/azure/azure-arc/servers/plan-evaluate-on-azure-virtual-machine). |
| Network | HTTPS to `packages.microsoft.com` (or your mirror) and to the Azure Arc endpoints ([Microsoft Learn: Network requirements](https://learn.microsoft.com/en-us/azure/azure-arc/servers/network-requirements)), directly, through a proxy, a private link scope or an Arc gateway. |
| Azure | The `Microsoft.HybridCompute`, `Microsoft.GuestConfiguration` and `Microsoft.HybridConnectivity` resource providers registered in each subscription, and an identity with the **Azure Connected Machine Onboarding** role (or Contributor) on each target resource group. |

## Supported systems

The systems Microsoft lists as getting new agent versions ([Microsoft Learn: Connected Machine agent prerequisites](https://learn.microsoft.com/en-us/azure/azure-arc/servers/prerequisites#supported-operating-systems)):

| Family | Systems (x86-64) | Acceptance tested in CI |
|---|---|---|
| RHEL | RHEL 8, 9 and 10, Rocky 8, 9 and 10, AlmaLinux 8 and 9, Oracle Linux 8, 9 and 10 | AlmaLinux 9, Rocky 10 |
| Amazon | Amazon Linux 2023 | No |
| Debian | Debian 13 | Debian 13 |
| Ubuntu | Ubuntu 22.04, 24.04 and 26.04 | Ubuntu 24.04 |
| SUSE | SLES 15 SP7 | SLES 15 |

Fedora is not supported, and the class fails on it. Arm64 works only on the systems Microsoft marks for it. The unit tests cover every system above.

## Installation

```bash
puppet module install libredevops-azure_arc
```

Or in a `Puppetfile`:

```ruby
mod 'libredevops-packages_microsoft_com', '1.0.0'
mod 'libredevops-azure_arc', '1.0.0'
```

## Quick start

In Hiera, with the secret encrypted by [hiera-eyaml](https://github.com/voxpupuli/hiera-eyaml) or any other backend:

```yaml
azure_arc::tenant_id: 00000000-0000-0000-0000-000000000000
azure_arc::subscription_id: 22222222-2222-2222-2222-222222222222
azure_arc::resource_group: rg-arc-prd-uks
azure_arc::location: uksouth
azure_arc::service_principal_id: 11111111-1111-1111-1111-111111111111
azure_arc::service_principal_secret: ENC[PKCS7,...]
```

```puppet
include azure_arc
```

The first run installs the agent and connects the server. Later runs change nothing while the server stays connected where its data says. The module's own Hiera data converts the secret, certificate and token to `Sensitive`, whatever backend they come from, so they never show in reports or logs.

## Onboarding targets

The class decides where each server goes from its parameters, so Hiera's hierarchy picks the target: a level per environment, per data centre, or per node. One hierarchy can onboard to many subscriptions and resource groups:

```yaml
# data/common.yaml: tenant, service principal and lock-down, shared by every server
azure_arc::tenant_id: 00000000-0000-0000-0000-000000000000
azure_arc::service_principal_id: 11111111-1111-1111-1111-111111111111
azure_arc::service_principal_secret: ENC[PKCS7,...]
azure_arc::config_mode: monitor

# data/environment/production.yaml
azure_arc::subscription_id: 22222222-2222-2222-2222-222222222222
azure_arc::resource_group: rg-arc-prd-uks
azure_arc::location: uksouth

# data/nodes/db01.corp.example.yaml: one server in its own resource group, with its own name
azure_arc::resource_group: rg-arc-prd-uks-data
azure_arc::resource_name: db01
```

`puppet lookup azure_arc::resource_group --node db01.corp.example` shows where a server will go.

### Servers already connected somewhere else

On each run the `azure_arc_connection` type compares the server's current connection (`azcmagent show`) with its target: tenant, subscription, resource group, region and cloud, and the resource name when you set one, without regard to case, and the region without regard to spaces.

- Same target: nothing changes.
- Different target, `reconnect => false` (the default): the run fails with the current resource ID, so nothing moves by accident.
- Different target, `reconnect => true`: the server is disconnected and connected to the new target. Disconnecting deletes the old Azure resource, unless `disconnect_local_only` is true. The new resource has a new resource ID, and extensions, policy assignments and anything else attached to the old one do not come with it.

The disconnect uses the same credentials, so they must be allowed to delete the old resource. When they cannot reach it, set `disconnect_local_only => true` and delete the old resource in Azure separately. Tags apply only when the server connects; to change them afterwards, change them in Azure.

## Signing in

The agent signs in on the server itself. The provider writes the sign-in details to a file in a new root-only temporary directory, runs `azcmagent connect --config` (or `disconnect`), and deletes the directory whether the command worked or not. This is the configuration file method Microsoft recommends, so the credentials never appear on a command line, in a process list or in shell history. Microsoft also recommends a service principal used only for onboarding, with as few permissions as possible.

| `auth_method` | Parameters | Notes |
|---|---|---|
| `service_principal_secret` (default) | `service_principal_id`, `service_principal_secret`, `tenant_id` | Keep the secret in hiera-eyaml or a secret store. |
| `service_principal_certificate` | `service_principal_id`, `service_principal_certificate`, `tenant_id` | The certificate and its private key, PEM encoded with no password, as the parameter's content. Microsoft calls certificates the more secure option. |
| `access_token` | `access_token` | A short-lived Azure Resource Manager token. It expires within hours, so it suits a one-off `puppet apply` more than a server checking in every half hour. |

A service principal limited to one resource group:

```bash
az ad sp create-for-rbac --name sp-arc-onboarding \
  --role "Azure Connected Machine Onboarding" \
  --scopes /subscriptions/22222222-2222-2222-2222-222222222222/resourceGroups/rg-arc-prd-uks
```

Removing servers (`absent`) deletes their Azure resources, which needs the **Azure Connected Machine Resource Administrator** role as well, unless you use `disconnect_local_only`. A server that was never connected needs no credentials to remove: the class reads the `azure_arc` fact to tell.

## Parameters

Every parameter is in [`REFERENCE.md`](./REFERENCE.md). In short:

| Parameters | What they set |
|---|---|
| `ensure`, `connect` | Present or absent, and whether to connect. |
| `package_ensure` | `installed`, `latest` or an exact version as the package manager lists it: `1.69.03579.1568` on apt, `1.69.03579-1568` on dnf and zypper. |
| `manage_repository`, `remove_repository` | Whether to add the repository, and to remove it with `absent`. A mirror is `packages_microsoft_com::url`. |
| `tenant_id`, `subscription_id`, `resource_group`, `location`, `cloud`, `resource_name`, `tags`, `private_link_scope_id`, `gateway_id`, `reconnect` | The target. |
| `auth_method`, `service_principal_id`, `service_principal_secret`, `service_principal_certificate`, `access_token`, `disconnect_local_only` | Signing in. |
| `config_mode`, `extensions_enabled`, `extensions_allowlist`, `extensions_blocklist`, `guest_configuration_enabled`, `incoming_connections_enabled`, `incoming_connections_ports`, `proxy_url`, `proxy_bypass`, `config_extra` | The local agent settings. Unset leaves a setting as it is. |

## Locking the agent down

The agent's local settings are applied with `azcmagent config` on the server, and Microsoft documents them as local only: nobody can change them from Azure, not even an Owner ([Microsoft Learn: Extensions security](https://learn.microsoft.com/en-us/azure/azure-arc/servers/security-extensions)). Each `azure_arc_config` reads the current value and changes only one that differs, and they all apply before the server connects, so it is locked down from its first heartbeat.

Microsoft's advice for locked-down servers:

- Prefer an allowlist to a blocklist, because new extensions are blocked until you allow them.
- Do not allow the Custom Script extension unless you need it, because it runs any command as root.
- Turn guest configuration off unless you need it, because a custom guest configuration policy could change the agent's settings.

Monitoring and Defender for Cloud only:

```yaml
azure_arc::extensions_allowlist:
  - Microsoft.Azure.Monitor/AzureMonitorLinuxAgent
  - Microsoft.Azure.AzureDefenderForServers/MDE.Linux
azure_arc::guest_configuration_enabled: false
azure_arc::incoming_connections_enabled: false
```

An empty list (`[]`) clears a list setting, and `''` clears the proxy.

### Monitor mode

`config_mode => 'monitor'` is Microsoft's one-setting lock-down: only monitoring and security extensions can be installed, and guest configuration is off. In monitor mode the agent manages the allowlist itself and refuses changes to it, so the class fails if you set `extensions_allowlist`, `extensions_blocklist` or `guest_configuration_enabled` alongside it. The mode is applied before every other setting, because switching it replaces the allowlist.

Extensions already installed are not removed by any of these settings. Remove them in Azure.

## Examples

### Lock down without connecting, then connect later

```puppet
class { 'azure_arc':
  connect     => false,
  config_mode => 'monitor',
}
```

Apply it again with `connect => true` (the default) and the target to connect. For golden images, Microsoft's guidance is to connect each server after it is built from the image, because two agents with the same identity behave inconsistently.

### Through a proxy, or private endpoints

```yaml
azure_arc::proxy_url: http://proxy.corp.example:8080
azure_arc::proxy_bypass: [Arc]
azure_arc::private_link_scope_id: /subscriptions/22222222-2222-2222-2222-222222222222/resourceGroups/rg-arc-prd-uks/providers/Microsoft.HybridCompute/privateLinkScopes/pls-arc-prd-uks
```

The package manager needs its own proxy settings to reach packages.microsoft.com. The module does not change them.

### Move servers to a new resource group

```yaml
azure_arc::resource_group: rg-arc-prd-uks-new
azure_arc::reconnect: true
```

### Remove the agent

```yaml
azure_arc::ensure: absent
azure_arc::remove_repository: true   # only if nothing else on the server uses packages.microsoft.com
```

### Alongside Defender for Endpoint

[`libredevops-mde_linux`](https://github.com/libre-devops/puppet-mde-linux) uses the same repository module, so both on one server share one definition of the repository.

## Troubleshooting

| Symptom | What to check |
|---|---|
| `azcmagent connect failed with exit code ...` and an `AZCM` code | The message shows the agent's own error. Microsoft explains each code at [aka.ms/arc/azcmerror](https://aka.ms/arc/azcmerror). `AZCM0041` (failed to get an access token) usually means a wrong tenant, client ID or secret, or an expired secret or token. |
| `This server is already connected as ...` | It is connected to a different target. Check its data with `puppet lookup`, or set `reconnect => true` to move it. |
| The run reports the server connected elsewhere when it is not | `subscription_id` is a name rather than the ID, or `location` is spelt differently from the region name Azure uses. |
| `In monitor mode the agent manages ...` | Remove the allowlist, blocklist and guest configuration parameters, or use `full` mode with your own allowlist. |
| `cannot modify specific config properties if not in full mode` | The agent was put in monitor mode outside Puppet. Set `config_mode => 'full'` to manage the lists. |
| `Unable to establish communication with himds server` (`AZCM0064`) | The agent's service, `himdsd`, is not running. The class starts it; check `journalctl -u himdsd`. |
| Network check failures during connect | Run `azcmagent check --location <region>` on the server, and compare with [Microsoft Learn: Network requirements](https://learn.microsoft.com/en-us/azure/azure-arc/servers/network-requirements). |

## OpenVox and Puppet

The module is written for [OpenVox](https://voxpupuli.org/openvox/), Vox Pupuli's community fork of Puppet, and works the same on Puppet 8, since the two share the language and the type and provider API. CI runs the unit tests on OpenVox 8, OpenVox 9 and Perforce's last public `puppet` gem (8.10), and the acceptance tests with OpenVox agents. Perforce's Puppet Core needs a licence to download, so its packages are not in the acceptance tests.

## Developing

You need Ruby 3.2 or later with its development headers and bundler, [just](https://github.com/casey/just), [uv](https://docs.astral.sh/uv/) for zizmor, and podman or Docker for the acceptance tests. CI runs the same recipes.

| Recipe | What it does |
|---|---|
| `just deps` | Installs the test and release gems into `vendor/bundle`. `PUPPET_GEM_VERSION='~> 8.10'` installs Perforce's puppet gem instead of OpenVox. |
| `just lint` | Syntax, puppet-lint with Vox Pupuli's plugins, the metadata, RuboCop, a check that `REFERENCE.md` is current, and zizmor on the workflows. |
| `just unit` | The unit tests: the class on every supported system, the types, the providers with `azcmagent` stubbed (the config file's permissions and deletion among them), the function and the fact. |
| `just acceptance <system> [collection]` | The acceptance tests in a container with a real OpenVox agent: the agent installed and locked down, each manifest applied twice (the second run must change nothing), monitor mode, lists cleared, then removed. `just acceptance debian13 openvox9`. |
| `just reference` | Writes `REFERENCE.md`. |
| `just build` | Builds the Forge archive into `pkg/`. |
| `just secrets` | Scans the git history with gitleaks. |

The containers cannot connect to Azure, and GitHub's hosted runners are Azure VMs, where Microsoft does not support Azure Arc. Test connecting, reconnecting and disconnecting against a lab server outside Azure, with a test subscription.

## Releasing

1. Move the Unreleased entries in [`CHANGELOG.md`](./CHANGELOG.md) under the new version, and set the version in `metadata.json`.
2. Run `just release 1.2.3`. It checks both, tags the commit, signed, and pushes the tag.
3. The Release workflow builds the archive, creates the GitHub release with it, and publishes it to the Forge with the `PUPPET_FORGE_API_KEY` secret, which the libre-devops organisation provides. If publishing fails, fix the cause and run the Release workflow by hand with the tag.

## Sources

Microsoft Learn pages this module is built from, as for the Ansible role.

| Topic | Page |
|---|---|
| Prerequisites and supported systems | [Connected Machine agent prerequisites](https://learn.microsoft.com/en-us/azure/azure-arc/servers/prerequisites) |
| Connect options and sign-in methods | [`azcmagent connect`](https://learn.microsoft.com/en-us/azure/azure-arc/servers/azcmagent-connect) |
| Disconnect | [`azcmagent disconnect`](https://learn.microsoft.com/en-us/azure/azure-arc/servers/azcmagent-disconnect) |
| The `--config` file | [`azcmagent` CLI reference](https://learn.microsoft.com/en-us/azure/azure-arc/servers/azcmagent) |
| Local settings | [`azcmagent config`](https://learn.microsoft.com/en-us/azure/azure-arc/servers/azcmagent-config) |
| Allowlists, blocklists and monitor mode | [Extensions security for Azure Arc-enabled servers](https://learn.microsoft.com/en-us/azure/azure-arc/servers/security-extensions) |
| Package installs and versions | [Manage the Azure Connected Machine agent](https://learn.microsoft.com/en-us/azure/azure-arc/servers/manage-agent) |

## Licence

[MIT](./LICENSE).
