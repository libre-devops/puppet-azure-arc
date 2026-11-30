# frozen_string_literal: true

Puppet::Type.newtype(:azure_arc_connection) do
  @doc = <<~DOC
    @summary Where the Azure Connected Machine agent connects the server in Azure.

    `present` connects the server with `azcmagent connect`, and `absent` disconnects it with
    `azcmagent disconnect`, which deletes its Azure resource unless `disconnect_local_only` is
    true. A server already connected to the target is left alone. A server connected somewhere
    else (another tenant, subscription, resource group, region, cloud or name) fails, unless
    `reconnect` is true: then it is disconnected first, and connected again.

    The agent signs in on the server: the credentials go into a root-only file in a new temporary
    directory, which is deleted straight after the command whether it worked or not, so they never
    appear on a command line or in a process list. Pass them as Sensitive values.

    The `azure_arc` class declares this from its parameters.

    @example
      azure_arc_connection { 'azure_arc':
        ensure                   => present,
        tenant_id                => '00000000-0000-0000-0000-000000000000',
        subscription_id          => '22222222-2222-2222-2222-222222222222',
        resource_group           => 'rg-arc-prd-uks',
        location                 => 'uksouth',
        service_principal_id     => '11111111-1111-1111-1111-111111111111',
        service_principal_secret => Sensitive('the secret'),
      }
  DOC

  ensurable do
    desc '`present` connects the server, `absent` disconnects it.'
    defaultvalues
    defaultto :present
  end

  newparam(:name, namevar: true) do
    desc 'A name for the connection. A server has only one.'
  end

  # Azure reports these as it stores them, which need not be the case they were given in.
  {
    tenant_id: 'Tenant of the subscription.',
    subscription_id: 'Subscription ID.',
    resource_group: 'Resource group.',
    cloud: 'The Azure cloud: `AzureCloud`, `AzureUSGovernment` or `AzureChinaCloud`.',
    resource_name: 'Name of the Azure resource. Unset lets the agent use the host name, and is not compared.',
  }.each do |property, description|
    newproperty(property) do
      desc description

      def insync?(is)
        is.to_s.casecmp?(should.to_s)
      end
    end
  end

  newproperty(:location) do
    desc 'Region, such as `uksouth`. Compared without regard to case or spaces, as Azure writes some regions with them.'

    def insync?(is)
      is.to_s.delete(' ').casecmp?(should.to_s.delete(' '))
    end
  end

  newparam(:tags) do
    desc 'Tags, applied when the server connects. Names cannot contain commas, equals signs or spaces, and values cannot contain commas or single quotes.'
    defaultto({})

    validate do |value|
      raise ArgumentError, 'tags must be a hash' unless value.is_a?(Hash)

      value.each do |tag, tag_value|
        raise ArgumentError, "Tag '#{tag}' cannot be passed to azcmagent connect: names cannot contain commas, equals signs or spaces, and values cannot contain commas or single quotes" unless tag.to_s.match?(%r{\A[^,=\s]+\z}) && !tag_value.to_s.match?(%r{[,']})
      end
    end
  end

  newparam(:private_link_scope_id) do
    desc 'Resource ID of an Azure Arc private link scope, for private endpoints.'
  end

  newparam(:gateway_id) do
    desc 'Resource ID of an Azure Arc gateway.'
  end

  newparam(:auth_method) do
    desc 'How the agent signs in to connect and disconnect.'
    newvalues('service_principal_secret', 'service_principal_certificate', 'access_token')
    defaultto 'service_principal_secret'
  end

  newparam(:service_principal_id) do
    desc 'Application (client) ID of the onboarding service principal.'
  end

  newparam(:service_principal_secret) do
    desc 'Its client secret.'
  end

  newparam(:service_principal_certificate) do
    desc 'Its certificate and private key, PEM encoded with no password.'
  end

  newparam(:access_token) do
    desc 'An Azure Resource Manager access token.'
  end

  newparam(:reconnect, boolean: true, parent: Puppet::Parameter::Boolean) do
    desc 'Disconnect a server connected somewhere other than the target, and connect it to the target.'
    defaultto false
  end

  newparam(:disconnect_local_only, boolean: true, parent: Puppet::Parameter::Boolean) do
    desc 'When disconnecting, reset the agent without deleting the Azure resource. Needs no credentials.'
    defaultto false
  end

  validate do
    next unless self[:ensure] == :present

    missing = %i[tenant_id subscription_id resource_group location].select { |property| self[property].nil? }
    raise ArgumentError, "Connecting needs #{missing.join(', ')}" unless missing.empty?
  end

  autorequire(:service) { ['himdsd'] }
  # Lock the agent down before it connects.
  autorequire(:azure_arc_config) { catalog.resources.select { |resource| resource.type == :azure_arc_config }.map(&:title) }
end
