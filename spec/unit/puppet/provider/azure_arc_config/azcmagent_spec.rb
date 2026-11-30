# frozen_string_literal: true

require 'spec_helper'

describe Puppet::Type.type(:azure_arc_config).provider(:azcmagent) do
  let(:azcmagent) { PuppetX::AzureArc::Azcmagent }
  let(:settings) { { 'extensions.allowlist' => ['A/B'], 'proxy.url' => '', 'extensions.blocklist' => [], 'guestconfiguration.enabled' => 'true' } }

  def provider_for(name, **params)
    resource = Puppet::Type.type(:azure_arc_config).new({ name: name, value: ['x'] }.merge(params))
    described_class.new(resource)
  end

  before do
    allow(azcmagent).to receive(:local_settings).and_return(settings)
    allow(azcmagent).to receive(:run)
  end

  it 'reads a list as the agent reports it' do
    expect(provider_for('extensions.allowlist').value).to eq(['A/B'])
  end

  it 'reads a single value as a one-item list' do
    expect(provider_for('guestconfiguration.enabled').value).to eq(['true'])
  end

  it 'treats an empty list or text as not set' do
    expect(provider_for('extensions.blocklist')).not_to be_exists
    expect(provider_for('proxy.url')).not_to be_exists
    expect(provider_for('extensions.allowlist')).to be_exists
  end

  it 'sets a list as one comma-separated value' do
    provider = provider_for('extensions.allowlist', value: ['A/B', 'C/D'], list: true)
    provider.value = ['A/B', 'C/D']
    expect(azcmagent).to have_received(:run).with('config', 'set', 'extensions.allowlist', 'A/B,C/D')
  end

  it 'sets a missing value when created' do
    provider = provider_for('proxy.url', value: ['http://proxy.example.com:8080'])
    provider.create
    expect(azcmagent).to have_received(:run).with('config', 'set', 'proxy.url', 'http://proxy.example.com:8080')
  end

  it 'clears a setting when destroyed' do
    provider_for('extensions.allowlist').destroy
    expect(azcmagent).to have_received(:run).with('config', 'clear', 'extensions.allowlist')
  end
end
