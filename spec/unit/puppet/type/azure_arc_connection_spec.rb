# frozen_string_literal: true

require 'spec_helper'

describe Puppet::Type.type(:azure_arc_connection) do
  let(:target) do
    { name: 'azure_arc', tenant_id: 'T', subscription_id: 'S', resource_group: 'rg-arc', location: 'uksouth' }
  end

  it 'needs the whole target to connect' do
    expect { described_class.new(name: 'azure_arc', tenant_id: 'T') }.to raise_error(Puppet::Error, %r{Connecting needs subscription_id, resource_group, location})
  end

  it 'needs no target to disconnect' do
    expect(described_class.new(name: 'azure_arc', ensure: :absent)[:ensure]).to eq(:absent)
  end

  it 'signs in with a service principal secret by default' do
    expect(described_class.new(target)[:auth_method]).to eq(:service_principal_secret)
  end

  it 'refuses a sign-in method azcmagent does not have' do
    expect { described_class.new(target.merge(auth_method: 'password')) }.to raise_error(Puppet::Error, %r{Invalid value})
  end

  it 'refuses a tag azcmagent cannot take' do
    expect { described_class.new(target.merge(tags: { 'Owner' => 'a,b' })) }.to raise_error(Puppet::Error, %r{Tag 'Owner' cannot be passed})
  end

  it 'compares the target without regard to case, as Azure stores it' do
    connection = described_class.new(target)
    expect(connection.property(:resource_group)).to be_insync('RG-ARC')
    expect(connection.property(:tenant_id)).to be_insync('t')
    expect(connection.property(:resource_group)).not_to be_insync('rg-other')
  end

  it 'compares the region without regard to spaces' do
    expect(described_class.new(target.merge(location: 'uksouth')).property(:location)).to be_insync('UK South')
  end

  it 'connects after every local setting' do
    catalog = Puppet::Resource::Catalog.new
    connection = described_class.new(target)
    setting = Puppet::Type.type(:azure_arc_config).new(name: 'extensions.enabled', value: ['false'])
    [connection, setting].each { |resource| catalog.add_resource(resource) }
    expect(connection.autorequire.map { |edge| edge.source.ref }).to include('Azure_arc_config[extensions.enabled]')
  end
end
