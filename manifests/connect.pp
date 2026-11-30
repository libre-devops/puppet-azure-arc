# @summary Connects the server to Azure Arc.
#
# @api private
class azure_arc::connect {
  azure_arc_connection { 'azure_arc':
    ensure                        => present,
    tenant_id                     => $azure_arc::tenant_id,
    subscription_id               => $azure_arc::subscription_id,
    resource_group                => $azure_arc::resource_group,
    location                      => $azure_arc::location,
    cloud                         => $azure_arc::cloud,
    resource_name                 => $azure_arc::resource_name,
    tags                          => $azure_arc::tags.map |$tag, $value| { [$tag, String($value)] }.convert_to(Hash),
    private_link_scope_id         => $azure_arc::private_link_scope_id,
    gateway_id                    => $azure_arc::gateway_id,
    auth_method                   => $azure_arc::auth_method,
    service_principal_id          => $azure_arc::service_principal_id,
    service_principal_secret      => $azure_arc::service_principal_secret,
    service_principal_certificate => $azure_arc::service_principal_certificate,
    access_token                  => $azure_arc::access_token,
    reconnect                     => $azure_arc::reconnect,
    disconnect_local_only         => $azure_arc::disconnect_local_only,
  }
}
