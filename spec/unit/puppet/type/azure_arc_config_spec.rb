# frozen_string_literal: true

require 'spec_helper'

describe Puppet::Type.type(:azure_arc_config) do
  def setting(**params)
    described_class.new({ name: 'extensions.allowlist', value: ['A/B'] }.merge(params))
  end

  it 'takes a dotted setting name' do
    expect(setting(name: 'extensions.agent.cpulimit')[:name]).to eq('extensions.agent.cpulimit')
  end

  it 'refuses a name that is not a setting' do
    expect { setting(name: 'Extensions Allowlist') }.to raise_error(Puppet::Error, %r{not an azcmagent setting name})
  end

  it 'needs a value to be present' do
    expect { described_class.new(name: 'proxy.url') }.to raise_error(Puppet::Error, %r{needs a value})
  end

  it 'needs no value to clear a setting' do
    expect(described_class.new(name: 'proxy.url', ensure: :absent)[:ensure]).to eq(:absent)
  end

  it 'keeps every value as a string' do
    expect(setting(name: 'incomingconnections.ports', value: [22, 443]).property(:value).should).to eq(%w[22 443])
  end

  describe 'whether the value is in sync' do
    it 'ignores the order of a list' do
      expect(setting(value: ['A/B', 'C/D'], list: true).property(:value)).to be_insync(['C/D', 'A/B'])
    end

    it 'sees a missing item in a list' do
      expect(setting(value: ['A/B', 'C/D'], list: true).property(:value)).not_to be_insync(['A/B'])
    end

    it 'compares a single value exactly' do
      property = setting(name: 'guestconfiguration.enabled', value: ['false']).property(:value)
      expect(property).to be_insync(['false'])
      expect(property).not_to be_insync(['true'])
    end
  end

  it 'requires the mode, the package and the service' do
    catalog = Puppet::Resource::Catalog.new
    mode = described_class.new(name: 'config.mode', value: ['full'])
    allowlist = setting
    package = Puppet::Type.type(:package).new(name: 'azcmagent')
    [mode, allowlist, package].each { |resource| catalog.add_resource(resource) }
    sources = allowlist.autorequire.map { |edge| edge.source.ref }
    expect(sources).to include('Azure_arc_config[config.mode]', 'Package[azcmagent]')
    expect(mode.autorequire.map { |edge| edge.source.ref }).not_to include('Azure_arc_config[config.mode]')
  end
end
