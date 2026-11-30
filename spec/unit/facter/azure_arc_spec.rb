# frozen_string_literal: true

require 'spec_helper'

describe 'azure_arc fact' do
  before do
    Facter.clear
    allow(Facter.fact(:kernel)).to receive(:value).and_return('Linux')
    allow(File).to receive(:executable?).and_call_original
    allow(File).to receive(:executable?).with('/opt/azcmagent/bin/azcmagent').and_return(true)
  end

  after { Facter.clear }

  def show(json)
    allow(Facter::Core::Execution).to receive(:execute).with('/opt/azcmagent/bin/azcmagent show --json', on_fail: nil, timeout: 60).and_return(json)
  end

  it 'reports a connected agent' do
    show('{"status":"Connected","agentVersion":"1.70.03595.1654","resourceId":"/subscriptions/s/x","resourceGroup":"rg-arc","location":"uksouth","tenantId":"t","subscriptionId":"s","resourceName":"web01","cloud":"AzureCloud","lastHeartbeat":"2026-11-30T20:00:00Z"}')
    expect(Facter.value(:azure_arc)).to eq(
      'status' => 'Connected', 'agent_version' => '1.70.03595.1654', 'resource_id' => '/subscriptions/s/x', 'resource_name' => 'web01',
      'tenant_id' => 't', 'subscription_id' => 's', 'resource_group' => 'rg-arc', 'location' => 'uksouth', 'cloud' => 'AzureCloud',
      'last_heartbeat' => '2026-11-30T20:00:00Z'
    )
  end

  it 'leaves out what a disconnected agent reports empty' do
    show('{"status":"Disconnected","agentVersion":"1.70.03595.1654","resourceId":"","location":""}')
    expect(Facter.value(:azure_arc)).to eq('status' => 'Disconnected', 'agent_version' => '1.70.03595.1654')
  end

  it 'is unset when the agent cannot answer' do
    show('{"status":"failed","error":{"code":"AZCM0064"}}')
    expect(Facter.value(:azure_arc)).to be_nil
  end

  it 'is unset when the agent is not installed' do
    allow(File).to receive(:executable?).with('/opt/azcmagent/bin/azcmagent').and_return(false)
    expect(Facter.value(:azure_arc)).to be_nil
  end
end
