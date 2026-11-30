# frozen_string_literal: true

require 'spec_helper'

describe Puppet::Type.type(:azure_arc_connection).provider(:azcmagent) do
  let(:azcmagent) { PuppetX::AzureArc::Azcmagent }
  let(:target) do
    {
      name: 'azure_arc', tenant_id: 'tenant', subscription_id: 'subscription', resource_group: 'rg-arc', location: 'uksouth',
      service_principal_id: 'client', service_principal_secret: 'secret',
    }
  end
  let(:connected) do
    {
      'resourceId' => '/subscriptions/subscription/resourceGroups/rg-arc/providers/Microsoft.HybridCompute/machines/web01',
      'tenantId' => 'tenant', 'subscriptionId' => 'subscription', 'resourceGroup' => 'rg-arc', 'location' => 'uksouth',
      'cloud' => 'AzureCloud', 'resourceName' => 'web01', 'status' => 'Connected',
    }
  end
  let(:calls) { [] }

  def provider_for(**params)
    described_class.new(Puppet::Type.type(:azure_arc_connection).new(target.merge(params).compact))
  end

  # Records each azcmagent --config call with the arguments the provider would write.
  before do
    allow(azcmagent).to receive(:installed?).and_return(true)
    allow(azcmagent).to receive(:with_config) do |command, arguments, files = {}, &block|
      arguments = block.call('/run/azure_arc.x', arguments) if block
      calls << [command, arguments, files]
    end
  end

  describe 'when the agent is disconnected' do
    before { allow(azcmagent).to receive(:show).and_return('resourceId' => '', 'status' => 'Disconnected') }

    it { expect(provider_for).not_to be_exists }

    it 'connects with the target and the service principal in the config file' do
      provider_for(tags: { 'Environment' => 'Production', 'Owner' => 'Platform Team' }).create
      expect(calls).to eq([['connect', {
                            'tenant-id' => 'tenant', 'subscription-id' => 'subscription', 'resource-group' => 'rg-arc',
                            'location' => 'uksouth', 'cloud' => 'AzureCloud', 'tags' => "Environment=Production,Owner='Platform Team'",
                            'service-principal-id' => 'client', 'service-principal-secret' => 'secret',
                          }, {},]])
    end

    it 'connects with a certificate written next to the config file' do
      provider_for(auth_method: 'service_principal_certificate', service_principal_secret: nil, service_principal_certificate: "a test certificate, not a real one\n").create
      command, arguments, files = calls.first
      expect(command).to eq('connect')
      expect(arguments).to include('service-principal-cert' => '/run/azure_arc.x/certificate.pem', 'service-principal-id' => 'client')
      expect(arguments).not_to have_key('service-principal-secret')
      expect(files).to eq('certificate.pem' => "a test certificate, not a real one\n")
    end

    it 'connects with an access token' do
      provider_for(auth_method: 'access_token', access_token: 'token').create
      expect(calls.first[1]).to include('access-token' => 'token')
      expect(calls.first[1]).not_to have_key('service-principal-id')
    end

    it 'fails before connecting when the method has no credentials' do
      expect { provider_for(service_principal_secret: nil).create }.to raise_error(Puppet::Error, %r{needs service_principal_secret})
    end
  end

  describe 'when the agent is connected' do
    before { allow(azcmagent).to receive(:show).and_return(connected) }

    it { expect(provider_for).to be_exists }

    it 'reads the target azcmagent reports' do
      provider = provider_for
      expect([provider.tenant_id, provider.resource_group, provider.location, provider.resource_name]).to eq(%w[tenant rg-arc uksouth web01])
    end

    it 'stops when the server is connected somewhere else' do
      expect { provider_for.resource_group = 'rg-new' }.to raise_error(Puppet::Error, %r{already connected as /subscriptions/.*/machines/web01.*Set reconnect to true})
    end

    it 'moves the server with reconnect, disconnecting first' do
      provider = provider_for(resource_group: 'rg-new', reconnect: true)
      provider.resource_group = 'rg-new'
      provider.location = 'ukwest'
      provider.flush
      expect(calls.map(&:first)).to eq(%w[disconnect connect])
      expect(calls.last[1]).to include('resource-group' => 'rg-new')
    end

    it 'disconnects with the credentials' do
      provider_for.destroy
      expect(calls).to eq([['disconnect', { 'service-principal-id' => 'client', 'tenant-id' => 'tenant', 'service-principal-secret' => 'secret' }, {}]])
    end

    it 'resets only the local agent with disconnect_local_only, needing no credentials' do
      provider_for(ensure: :absent, service_principal_secret: nil, disconnect_local_only: true).destroy
      expect(calls).to eq([['disconnect', { 'force-local-only' => true }, {}]])
    end
  end

  it 'is not connected when the agent is not installed' do
    allow(azcmagent).to receive(:installed?).and_return(false)
    expect(provider_for(ensure: :absent)).not_to be_exists
  end
end
