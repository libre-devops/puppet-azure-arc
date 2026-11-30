# @summary Install, lock down, connect and disconnect the Azure Connected Machine agent (Azure Arc).
#
# With `ensure => present` (the default) it adds Microsoft's packages.microsoft.com repository and
# signing keys (through `libredevops-packages_microsoft_com`), installs `azcmagent`, applies the
# local agent settings you give, and connects the server to the subscription and resource group
# in its parameters. A server already connected there is left alone. With `connect => false` it
# does the same without connecting, to lock the agent down before anyone can connect it, or in a
# golden image.
#
# With `ensure => absent` it disconnects the server, which deletes its Azure resource (or only
# resets the agent, with `disconnect_local_only`), then removes the agent.
#
# Each server's target is ordinary class data, so Hiera's hierarchy onboards servers to as many
# subscriptions and resource groups as it describes.
#
# The agent signs in on the server itself: the credentials reach it in a root-only file in a new
# temporary directory, which is deleted straight after `azcmagent connect` or `disconnect`
# whether it worked or not, so they never appear on a command line or in a process list. Give
# them as Sensitive values; from Hiera they are converted to Sensitive whatever the backend.
#
# @example Connect a server with a service principal, the secret from Hiera eyaml
#   class { 'azure_arc':
#     tenant_id            => '00000000-0000-0000-0000-000000000000',
#     subscription_id      => '22222222-2222-2222-2222-222222222222',
#     resource_group       => 'rg-arc-prd-uks',
#     location             => 'uksouth',
#     service_principal_id => '11111111-1111-1111-1111-111111111111',
#     service_principal_secret => Sensitive(lookup('arc_onboarding_secret')),
#   }
#
# @example Lock the agent down without connecting it
#   class { 'azure_arc':
#     connect     => false,
#     config_mode => 'monitor',
#   }
#
# @example Remove the agent from a server that was connected
#   class { 'azure_arc':
#     ensure                => absent,
#     disconnect_local_only => true,
#   }
#
# @param ensure
#   `present` installs, configures and connects the agent. `absent` disconnects the server and
#   removes the agent.
# @param connect
#   Connect the server. `false` installs and configures the agent only.
# @param package_ensure
#   `installed`, `latest`, or an exact version as the package manager lists it:
#   `1.69.03579.1568` on apt, `1.69.03579-1568` on dnf and zypper.
# @param manage_repository
#   Add the packages.microsoft.com repository and keys. Set `false` when the node already gets
#   `azcmagent` from somewhere else, such as Red Hat Satellite or an internal mirror. To use a
#   mirror with the same layout as packages.microsoft.com, set `packages_microsoft_com::url`.
# @param remove_repository
#   With `absent`, also remove the repository definition. Off by default because other Microsoft
#   agents, such as Defender for Endpoint, use the same one.
# @param tenant_id
#   Tenant of the subscription. Required to connect.
# @param subscription_id
#   Subscription ID, not its name, so the module can compare it with the current connection.
#   Required to connect.
# @param resource_group
#   Resource group. Required to connect.
# @param location
#   Region, such as `uksouth`. Required to connect.
# @param cloud
#   The Azure cloud.
# @param resource_name
#   Name of the Azure resource. Unset lets the agent use the host name. It cannot change without
#   reconnecting.
# @param tags
#   Tags, applied when the server connects. Names cannot contain commas, equals signs or spaces,
#   and values cannot contain commas or single quotes.
# @param private_link_scope_id
#   Resource ID of an Azure Arc private link scope, for private endpoints.
# @param gateway_id
#   Resource ID of an Azure Arc gateway.
# @param auth_method
#   How the agent signs in to connect and disconnect.
# @param service_principal_id
#   Application (client) ID of the onboarding service principal.
# @param service_principal_secret
#   Its client secret.
# @param service_principal_certificate
#   Its certificate and private key, PEM encoded with no password. Microsoft calls certificates
#   the more secure option.
# @param access_token
#   An Azure Resource Manager access token. Tokens are short lived, so this suits a one-off
#   `puppet apply` more than a server checking in every half hour.
# @param reconnect
#   A server already connected somewhere other than the target fails the run. `true` disconnects
#   it and connects it to the target instead.
# @param disconnect_local_only
#   When disconnecting, reset the agent without deleting the Azure resource
#   (`azcmagent disconnect --force-local-only`), for example when the resource was already
#   deleted. Needs no credentials.
# @param config_mode
#   `config.mode`: `full`, or `monitor`, Microsoft's one-setting lock-down, in which only
#   monitoring and security extensions can be installed and guest configuration is off. Unset
#   leaves it as it is, as for every setting below.
# @param extensions_enabled
#   `extensions.enabled`: whether the extension manager runs.
# @param extensions_allowlist
#   `extensions.allowlist`, as `Publisher/Type` names. `[]` clears it.
# @param extensions_blocklist
#   `extensions.blocklist`, as `Publisher/Type` names. `[]` clears it.
# @param guest_configuration_enabled
#   `guestconfiguration.enabled`.
# @param incoming_connections_enabled
#   `incomingconnections.enabled`: remote access to the server through Azure.
# @param incoming_connections_ports
#   `incomingconnections.ports`. `[]` clears it.
# @param proxy_url
#   `proxy.url`. `''` clears it.
# @param proxy_bypass
#   `proxy.bypass`, such as `['Arc']`. `[]` clears it.
# @param config_extra
#   Any other `azcmagent config` property by name, such as `{ 'extensions.agent.cpulimit' => 10 }`.
class azure_arc (
  Enum['present', 'absent'] $ensure = 'present',
  Boolean $connect = true,
  String[1] $package_ensure = 'installed',
  Boolean $manage_repository = true,
  Boolean $remove_repository = false,
  Optional[String[1]] $tenant_id = undef,
  Optional[String[1]] $subscription_id = undef,
  Optional[String[1]] $resource_group = undef,
  Optional[String[1]] $location = undef,
  Enum['AzureCloud', 'AzureUSGovernment', 'AzureChinaCloud'] $cloud = 'AzureCloud',
  Optional[String[1]] $resource_name = undef,
  Hash[Pattern[/\A[^,=\s]+\z/], Variant[String, Numeric, Boolean]] $tags = {},
  Optional[String[1]] $private_link_scope_id = undef,
  Optional[String[1]] $gateway_id = undef,
  Enum['service_principal_secret', 'service_principal_certificate', 'access_token'] $auth_method = 'service_principal_secret',
  Optional[String[1]] $service_principal_id = undef,
  Optional[Sensitive[String[1]]] $service_principal_secret = undef,
  Optional[Sensitive[String[1]]] $service_principal_certificate = undef,
  Optional[Sensitive[String[1]]] $access_token = undef,
  Boolean $reconnect = false,
  Boolean $disconnect_local_only = false,
  Optional[Enum['full', 'monitor']] $config_mode = undef,
  Optional[Boolean] $extensions_enabled = undef,
  Optional[Array[String[1]]] $extensions_allowlist = undef,
  Optional[Array[String[1]]] $extensions_blocklist = undef,
  Optional[Boolean] $guest_configuration_enabled = undef,
  Optional[Boolean] $incoming_connections_enabled = undef,
  Optional[Array[Integer[1, 65535]]] $incoming_connections_ports = undef,
  Optional[String] $proxy_url = undef,
  Optional[Array[String[1]]] $proxy_bypass = undef,
  Hash[String[1], Variant[String, Boolean, Integer, Array[Variant[String, Integer]]]] $config_extra = {},
) {
  $os = $facts['os']
  # Every system Microsoft supports runs systemd, which the agent's services need.
  unless $os['family'] in ['RedHat', 'Debian', 'Suse'] and $os['name'] != 'Fedora' and $os['architecture'] in ['x86_64', 'amd64', 'aarch64', 'arm64'] {
    fail("The Azure Connected Machine agent needs a supported RHEL, Debian, Ubuntu, SUSE or Amazon Linux system on x86-64 or Arm64. This node is ${os['name']} ${os['release']['full']} on ${os['architecture']}.")
  }

  $tags.each |String $tag, $value| {
    if String($value) =~ /[,']/ {
      fail("Tag '${tag}' cannot be passed to azcmagent connect: values cannot contain commas or single quotes. Set it in Azure after the server is connected instead.")
    }
  }

  $full_mode_only = {
    'extensions_allowlist'        => $extensions_allowlist,
    'extensions_blocklist'        => $extensions_blocklist,
    'guest_configuration_enabled' => $guest_configuration_enabled,
  }.filter |$name, $value| { $value =~ NotUndef }.keys
  if $config_mode == 'monitor' and !$full_mode_only.empty {
    fail("In monitor mode the agent manages extensions_allowlist, extensions_blocklist and guest_configuration_enabled itself and refuses changes to them, but ${full_mode_only.join(', ')} is set. Leave them unset, or use config_mode full with your own lists.")
  }

  if $ensure == 'present' and $connect {
    $target = {
      'tenant_id'       => $tenant_id,
      'subscription_id' => $subscription_id,
      'resource_group'  => $resource_group,
      'location'        => $location,
    }.filter |$name, $value| { $value =~ Undef }.keys
    unless $target.empty {
      fail("Connecting needs tenant_id, subscription_id, resource_group and location, but ${target.join(', ')} is not set. Set connect to false to install the agent without connecting it.")
    }
  }

  # Connecting needs credentials, and so does disconnecting a server the agent reports connected,
  # unless only the local agent is reset.
  $connected = $facts.dig('azure_arc', 'resource_id') =~ String[1]
  $signs_in = ($ensure == 'present' and $connect) or ($ensure == 'absent' and $connected and !$disconnect_local_only)
  $credentials = {
    'tenant_id'                     => $tenant_id,
    'service_principal_id'          => $service_principal_id,
    'service_principal_secret'      => $service_principal_secret,
    'service_principal_certificate' => $service_principal_certificate,
    'access_token'                  => $access_token,
  }
  $missing = azure_arc::missing_credentials($auth_method, $credentials)
  if $signs_in and !$missing.empty {
    fail("auth_method is ${auth_method}, which needs ${missing.join(', ')}. service_principal_secret needs tenant_id, service_principal_id and service_principal_secret; service_principal_certificate needs tenant_id, service_principal_id and service_principal_certificate; access_token needs access_token.")
  }

  if $ensure == 'present' {
    contain azure_arc::install
    contain azure_arc::config
    Class['azure_arc::install'] -> Class['azure_arc::config']

    if $connect {
      contain azure_arc::connect
      Class['azure_arc::config'] -> Class['azure_arc::connect']
    }
  } else {
    contain azure_arc::remove
  }
}
