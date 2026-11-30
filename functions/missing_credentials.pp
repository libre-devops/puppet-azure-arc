# @summary The credentials a sign-in method needs that are not set.
#
# @api private
#
# @param auth_method
#   The sign-in method: `service_principal_secret`, `service_principal_certificate` or
#   `access_token`.
# @param values
#   The credential parameters by name, unset ones as `undef`.
#
# @return The names of the parameters the method needs that are unset, in order.
function azure_arc::missing_credentials(
  String[1] $auth_method,
  Hash[String[1], Any] $values,
) >> Array[String[1]] {
  $needed = $auth_method ? {
    'service_principal_secret'      => ['tenant_id', 'service_principal_id', 'service_principal_secret'],
    'service_principal_certificate' => ['tenant_id', 'service_principal_id', 'service_principal_certificate'],
    default                         => ['access_token'],
  }
  $needed.filter |String $name| { $values[$name] =~ Undef }
}
