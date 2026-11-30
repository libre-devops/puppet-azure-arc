# @summary Disconnects the server and removes the agent.
#
# Microsoft's uninstall: apt purge on Debian and Ubuntu, a package removal elsewhere. Microsoft's
# uninstall guide removes the server's extensions from Azure before this step.
#
# @api private
class azure_arc::remove {
  azure_arc_connection { 'azure_arc':
    ensure                        => absent,
    auth_method                   => $azure_arc::auth_method,
    tenant_id                     => $azure_arc::tenant_id,
    service_principal_id          => $azure_arc::service_principal_id,
    service_principal_secret      => $azure_arc::service_principal_secret,
    service_principal_certificate => $azure_arc::service_principal_certificate,
    access_token                  => $azure_arc::access_token,
    disconnect_local_only         => $azure_arc::disconnect_local_only,
  }

  $package_ensure = $facts['os']['family'] ? {
    'Debian' => purged,
    default  => absent,
  }
  package { 'azcmagent':
    ensure  => $package_ensure,
    require => Azure_arc_connection['azure_arc'],
  }

  if $azure_arc::manage_repository and $azure_arc::remove_repository {
    include packages_microsoft_com
    Packages_microsoft_com::Repository <| title == 'prod' |> { ensure => absent }
  }
}
