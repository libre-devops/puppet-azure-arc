# frozen_string_literal: true

require 'spec_helper_acceptance'

# RSpec runs a group's own examples before its nested groups, and 'an idempotent resource' is a
# nested group, so every check after it is in a describe block of its own, to run after the
# manifest is applied.
#
# The containers cannot connect to Azure, and GitHub's hosted runners are Azure VMs, where
# Microsoft does not support Azure Arc. These install and lock down the agent; connecting,
# reconnecting and disconnecting are for a lab server outside Azure with a test subscription.
describe 'azure_arc' do
  # A fact from this module, which `puppet facts` loads from the module path.
  def module_fact(name)
    JSON.parse(shell("puppet facts show #{name} --render-as json").stdout)[name]
  end

  def setting(key)
    JSON.parse(shell('/opt/azcmagent/bin/azcmagent config list --json').stdout)['LocalSettings'].find { |entry| entry['Key'] == key }&.fetch('Value')
  end

  context 'installed and locked down, not connected' do
    it_behaves_like 'an idempotent resource' do
      let(:manifest) do
        <<~PUPPET
          class { 'azure_arc':
            connect                      => false,
            extensions_allowlist         => [
              'Microsoft.Azure.Monitor/AzureMonitorLinuxAgent',
              'Microsoft.Azure.AzureDefenderForServers/MDE.Linux',
            ],
            guest_configuration_enabled  => false,
            incoming_connections_enabled => false,
            incoming_connections_ports   => [22],
            proxy_url                    => 'http://proxy.example.com:8080',
            proxy_bypass                 => ['Arc'],
            config_extra                 => { 'extensions.agent.cpulimit' => 10 },
          }
        PUPPET
      end
    end

    describe package('azcmagent') do
      it { is_expected.to be_installed }
    end

    describe service('himdsd') do
      it { is_expected.to be_enabled }
      it { is_expected.to be_running }
    end

    describe 'the local settings' do
      it 'are each as given' do
        expect(setting('extensions.allowlist')).to contain_exactly('Microsoft.Azure.Monitor/AzureMonitorLinuxAgent', 'Microsoft.Azure.AzureDefenderForServers/MDE.Linux')
        expect(setting('guestconfiguration.enabled')).to eq('false')
        expect(setting('incomingconnections.enabled')).to eq('false')
        expect(setting('incomingconnections.ports')).to eq(['22'])
        expect(setting('proxy.url')).to eq('http://proxy.example.com:8080')
        expect(setting('proxy.bypass')).to eq(['Arc'])
        expect(setting('extensions.agent.cpulimit')).to eq('10')
      end
    end

    describe 'the azure_arc fact' do
      it 'reports the agent, disconnected' do
        expect(module_fact('azure_arc')).to include('status' => 'Disconnected', 'agent_version' => match(%r{\A\d+\.\d+\.}))
      end
    end
  end

  context 'with the lists and the proxy cleared, in monitor mode' do
    it_behaves_like 'an idempotent resource' do
      let(:manifest) do
        <<~PUPPET
          class { 'azure_arc':
            connect                    => false,
            config_mode                => 'monitor',
            incoming_connections_ports => [],
            proxy_url                  => '',
            proxy_bypass               => [],
          }
        PUPPET
      end
    end

    describe 'the local settings' do
      it 'are in monitor mode, with what monitor mode turns off, and cleared' do
        expect(setting('config.mode')).to eq('monitor')
        expect(setting('guestconfiguration.enabled')).to eq('false')
        expect(setting('incomingconnections.ports')).to eq([])
        expect(setting('proxy.url')).to eq('')
      end
    end
  end

  context 'removed from a server that was never connected' do
    it_behaves_like 'an idempotent resource' do
      let(:manifest) { "class { 'azure_arc': ensure => absent }" }
    end

    describe package('azcmagent') do
      it { is_expected.not_to be_installed }
    end
  end
end
