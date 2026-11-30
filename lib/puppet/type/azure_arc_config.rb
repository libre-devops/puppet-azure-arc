# frozen_string_literal: true

Puppet::Type.newtype(:azure_arc_config) do
  @doc = <<~DOC
    @summary A local setting of the Azure Connected Machine agent, as `azcmagent config` manages it.

    Microsoft documents these settings as local only: nobody can change them from Azure, not even
    an Owner. The provider reads what the agent reports and changes a setting only when it
    differs, so a second run changes nothing. Every setting requires `config.mode` when it is in
    the catalogue, because switching mode replaces the extension allowlist.

    The `azure_arc` class declares these from its parameters; declare them yourself only for a
    setting it does not cover.

    @example Allow only the Azure Monitor agent's extension
      azure_arc_config { 'extensions.allowlist':
        value => ['Microsoft.Azure.Monitor/AzureMonitorLinuxAgent'],
        list  => true,
      }

    @example Clear the proxy
      azure_arc_config { 'proxy.url':
        ensure => absent,
      }
  DOC

  ensurable do
    desc '`present` sets the value. `absent` clears a list or text setting.'
    defaultvalues
    defaultto :present
  end

  newparam(:name, namevar: true) do
    desc 'The setting, as `azcmagent config list` names it, such as `extensions.allowlist`.'

    validate do |value|
      raise ArgumentError, "#{value} is not an azcmagent setting name, such as extensions.allowlist" unless value.is_a?(String) && value.match?(%r{\A[a-z]+(\.[a-z]+)+\z})
    end
  end

  newparam(:list, boolean: true, parent: Puppet::Parameter::Boolean) do
    desc 'Whether the setting is a list, whose order does not matter, such as `extensions.allowlist`.'
    defaultto false
  end

  newproperty(:value, array_matching: :all) do
    desc 'The value as the agent reports it: a list of strings, or one string (`"true"` or `"false"` for a boolean).'

    munge(&:to_s)

    def insync?(is)
      return false unless is.is_a?(Array)

      resource[:list] ? is.sort == should.sort : is == should
    end
  end

  validate do
    raise ArgumentError, "azure_arc_config[#{self[:name]}] needs a value" if self[:ensure] == :present && self[:value].nil?
  end

  autorequire(:package) { ['azcmagent'] }
  autorequire(:service) { ['himdsd'] }
  autorequire(:azure_arc_config) { (self[:name] == 'config.mode') ? [] : ['config.mode'] }
end
