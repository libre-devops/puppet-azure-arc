# Install and lock down the Azure Connected Machine agent without connecting it.
# `puppet apply examples/init.pp`.
class { 'azure_arc':
  connect                      => false,
  extensions_allowlist         => [
    'Microsoft.Azure.Monitor/AzureMonitorLinuxAgent',
    'Microsoft.Azure.AzureDefenderForServers/MDE.Linux',
  ],
  guest_configuration_enabled  => false,
  incoming_connections_enabled => false,
}
