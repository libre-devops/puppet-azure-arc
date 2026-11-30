# @summary Installs the Azure Connected Machine agent and starts its service.
#
# @api private
class azure_arc::install {
  if $azure_arc::manage_repository {
    include packages_microsoft_com
    realize(Packages_microsoft_com::Repository['prod'])
    Class['packages_microsoft_com'] -> Package['azcmagent']
  }

  # The package's install script writes /etc/cron.d/azcmagent_autoupgrade and fails when the
  # directory is missing, as on minimal installs without cron. An exec rather than a file
  # resource, so a cron module managing the directory can sit alongside this one.
  exec { 'azure_arc /etc/cron.d':
    command => 'mkdir -p /etc/cron.d',
    path    => ['/usr/bin', '/bin'],
    creates => '/etc/cron.d',
    before  => Package['azcmagent'],
  }

  package { 'azcmagent':
    ensure => $azure_arc::package_ensure,
  }

  # The package enables the agent's services. azcmagent config stops and disables the extension
  # and guest configuration services when they are switched off, so only the core service is
  # managed here: it must always run.
  service { 'himdsd':
    ensure  => running,
    enable  => true,
    require => Package['azcmagent'],
  }
}
