# @summary Applies the local agent settings with azcmagent config.
#
# Only settings that differ from what the agent reports are changed, so a second run changes
# nothing. Microsoft documents these controls as local only: nobody can change them from Azure,
# not even an Owner. The mode goes first (each `azure_arc_config` requires it), because switching
# to monitor mode replaces the extension allowlist and turns guest configuration off.
#
# @api private
class azure_arc::config {
  $requested = {
    'config.mode'                 => $azure_arc::config_mode,
    'extensions.enabled'          => $azure_arc::extensions_enabled,
    'extensions.allowlist'        => $azure_arc::extensions_allowlist,
    'extensions.blocklist'        => $azure_arc::extensions_blocklist,
    'guestconfiguration.enabled'  => $azure_arc::guest_configuration_enabled,
    'incomingconnections.enabled' => $azure_arc::incoming_connections_enabled,
    'incomingconnections.ports'   => $azure_arc::incoming_connections_ports,
    'proxy.url'                   => $azure_arc::proxy_url,
    'proxy.bypass'                => $azure_arc::proxy_bypass,
  } + $azure_arc::config_extra

  $requested.filter |$key, $value| { $value =~ NotUndef }.each |String $key, $value| {
    # The agent reports booleans as "true" and "false", and lists as lists of strings.
    $list = $value =~ Array
    $setting = $list ? {
      true    => $value.map |$item| { String($item) },
      default => [String($value)],
    }
    # An empty list, or an empty proxy URL, clears the setting.
    if $setting.empty or $setting == [''] {
      azure_arc_config { $key:
        ensure => absent,
        list   => $list,
      }
    } else {
      azure_arc_config { $key:
        ensure => present,
        value  => $setting,
        list   => $list,
      }
    }
  }
}
