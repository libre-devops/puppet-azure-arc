# frozen_string_literal: true

require 'spec_helper'

describe 'azure_arc' do
  let(:target) do
    {
      tenant_id: '00000000-0000-0000-0000-000000000000',
      subscription_id: '22222222-2222-2222-2222-222222222222',
      resource_group: 'rg-arc-prd-uks',
      location: 'uksouth',
      service_principal_id: '11111111-1111-1111-1111-111111111111',
      service_principal_secret: sensitive('not-a-real-secret'),
    }
  end

  on_supported_os.each do |os, os_facts|
    context "on #{os}" do
      let(:facts) { os_facts }

      context 'with a target and a service principal' do
        let(:params) { target }

        it { is_expected.to compile.with_all_deps }

        it 'installs the agent from Microsoft production repository' do
          is_expected.to contain_class('packages_microsoft_com')
          is_expected.to contain_packages_microsoft_com__repository('prod')
          is_expected.to contain_package('azcmagent').with_ensure('installed').that_requires('Class[packages_microsoft_com]')
          is_expected.to contain_exec('azure_arc /etc/cron.d').that_comes_before('Package[azcmagent]')
          is_expected.to contain_service('himdsd').with(ensure: 'running', enable: true)
        end

        it 'connects the server, after the settings' do
          is_expected.to contain_azure_arc_connection('azure_arc').with(
            ensure: 'present',
            tenant_id: '00000000-0000-0000-0000-000000000000',
            subscription_id: '22222222-2222-2222-2222-222222222222',
            resource_group: 'rg-arc-prd-uks',
            location: 'uksouth',
            cloud: 'AzureCloud',
            auth_method: 'service_principal_secret',
            service_principal_id: '11111111-1111-1111-1111-111111111111',
            service_principal_secret: sensitive('not-a-real-secret'),
            reconnect: false,
          )
          is_expected.to contain_class('azure_arc::connect').that_requires('Class[azure_arc::config]')
        end

        it 'leaves every setting alone that is not set' do
          is_expected.not_to contain_azure_arc_config('config.mode')
          is_expected.not_to contain_azure_arc_config('extensions.allowlist')
        end
      end

      context 'with ensure absent' do
        let(:params) { { ensure: 'absent', disconnect_local_only: true } }

        it { is_expected.to compile.with_all_deps }
        it { is_expected.to contain_azure_arc_connection('azure_arc').with(ensure: 'absent', disconnect_local_only: true) }

        it 'removes the package after disconnecting, purging it on Debian and Ubuntu' do
          is_expected.to contain_package('azcmagent')
            .with_ensure((os_facts[:os]['family'] == 'Debian') ? 'purged' : 'absent')
            .that_requires('Azure_arc_connection[azure_arc]')
        end

        it 'keeps the repository, which other agents may use' do
          is_expected.not_to contain_class('packages_microsoft_com')
        end
      end
    end
  end

  context 'on RHEL 9' do
    let(:facts) { on_supported_os['redhat-9-x86_64'] }

    context 'with the agent locked down' do
      let(:params) do
        target.merge(
          extensions_allowlist: ['Microsoft.Azure.Monitor/AzureMonitorLinuxAgent', 'Microsoft.Azure.AzureDefenderForServers/MDE.Linux'],
          guest_configuration_enabled: false,
          incoming_connections_enabled: false,
          incoming_connections_ports: [22],
          proxy_url: 'http://proxy.example.com:8080',
          proxy_bypass: ['Arc'],
          config_extra: { 'extensions.agent.cpulimit' => 10 },
        )
      end

      it 'applies each setting as the agent reports it' do
        is_expected.to contain_azure_arc_config('extensions.allowlist').with(
          ensure: 'present', list: true,
          value: ['Microsoft.Azure.Monitor/AzureMonitorLinuxAgent', 'Microsoft.Azure.AzureDefenderForServers/MDE.Linux']
        )
        is_expected.to contain_azure_arc_config('guestconfiguration.enabled').with(ensure: 'present', list: false, value: ['false'])
        is_expected.to contain_azure_arc_config('incomingconnections.enabled').with_value(['false'])
        is_expected.to contain_azure_arc_config('incomingconnections.ports').with(list: true, value: ['22'])
        is_expected.to contain_azure_arc_config('proxy.url').with_value(['http://proxy.example.com:8080'])
        is_expected.to contain_azure_arc_config('proxy.bypass').with(list: true, value: ['Arc'])
        is_expected.to contain_azure_arc_config('extensions.agent.cpulimit').with_value(['10'])
      end
    end

    context 'with lists and the proxy cleared' do
      let(:params) { target.merge(extensions_blocklist: [], proxy_url: '') }

      it { is_expected.to contain_azure_arc_config('extensions.blocklist').with(ensure: 'absent', list: true) }
      it { is_expected.to contain_azure_arc_config('proxy.url').with(ensure: 'absent', list: false) }
    end

    context 'with monitor mode' do
      let(:params) { target.merge(config_mode: 'monitor', incoming_connections_enabled: false) }

      it { is_expected.to contain_azure_arc_config('config.mode').with_value(['monitor']) }
    end

    context 'with monitor mode and a setting it locks' do
      let(:params) { target.merge(config_mode: 'monitor', extensions_allowlist: ['Allow/None']) }

      it { is_expected.to compile.and_raise_error(%r{In monitor mode the agent manages .* but extensions_allowlist is set}) }
    end

    context 'without connecting' do
      let(:params) { { connect: false, config_mode: 'monitor' } }

      it { is_expected.to compile.with_all_deps }
      it { is_expected.not_to contain_azure_arc_connection('azure_arc') }
      it { is_expected.to contain_azure_arc_config('config.mode') }
    end

    context 'with no target' do
      let(:params) { { resource_group: 'rg-arc-prd-uks' } }

      it { is_expected.to compile.and_raise_error(%r{Connecting needs .* but tenant_id, subscription_id, location is not set}) }
    end

    context 'with a certificate but no certificate given' do
      let(:params) { target.merge(auth_method: 'service_principal_certificate') }

      it { is_expected.to compile.and_raise_error(%r{auth_method is service_principal_certificate, which needs service_principal_certificate\.}) }
    end

    context 'with an access token' do
      let(:params) { target.reject { |name, _value| name.to_s.start_with?('service_principal') }.merge(auth_method: 'access_token', access_token: sensitive('token')) }

      it { is_expected.to contain_azure_arc_connection('azure_arc').with(auth_method: 'access_token', access_token: sensitive('token')) }
    end

    context 'with a tag value azcmagent cannot take' do
      let(:params) { target.merge(tags: { 'Owner' => "O'Brien" }) }

      it { is_expected.to compile.and_raise_error(%r{Tag 'Owner' cannot be passed}) }
    end

    context 'with a tag name azcmagent cannot take' do
      let(:params) { target.merge(tags: { 'Cost Centre' => '1234' }) }

      it { is_expected.to compile.and_raise_error(%r{parameter 'tags' key of entry 'Cost Centre' expects a match}) }
    end

    context 'with tags' do
      let(:params) { target.merge(tags: { 'Environment' => 'Production', 'CostCentre' => 1234 }) }

      it { is_expected.to contain_azure_arc_connection('azure_arc').with_tags('Environment' => 'Production', 'CostCentre' => '1234') }
    end

    context 'without managing the repository' do
      let(:params) { target.merge(manage_repository: false) }

      it { is_expected.not_to contain_class('packages_microsoft_com') }
      it { is_expected.to contain_package('azcmagent') }
    end

    context 'removing a connected server without credentials' do
      let(:facts) { on_supported_os['redhat-9-x86_64'].merge(azure_arc: { 'resource_id' => '/subscriptions/2222/resourceGroups/rg/providers/Microsoft.HybridCompute/machines/web01' }) }
      let(:params) { { ensure: 'absent' } }

      it { is_expected.to compile.and_raise_error(%r{auth_method is service_principal_secret, which needs tenant_id, service_principal_id, service_principal_secret}) }
    end

    context 'removing the agent and the repository' do
      let(:params) { { ensure: 'absent', remove_repository: true } }

      it { is_expected.to contain_file('/etc/yum.repos.d/microsoft-prod.repo').with_ensure('absent') }
    end
  end

  context 'on Fedora' do
    let(:facts) { on_supported_os['redhat-9-x86_64'].merge(os: on_supported_os['redhat-9-x86_64'][:os].merge('name' => 'Fedora')) }
    let(:params) { target }

    it { is_expected.to compile.and_raise_error(%r{needs a supported RHEL}) }
  end
end
