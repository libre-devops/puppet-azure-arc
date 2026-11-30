# frozen_string_literal: true

require 'spec_helper'

describe 'azure_arc::missing_credentials' do
  let(:all) do
    {
      'tenant_id' => 't', 'service_principal_id' => 'id', 'service_principal_secret' => 's',
      'service_principal_certificate' => 'c', 'access_token' => 'a',
    }
  end

  it { is_expected.to run.with_params('service_principal_secret', all).and_return([]) }
  it { is_expected.to run.with_params('service_principal_secret', all.merge('tenant_id' => nil, 'service_principal_secret' => nil)).and_return(%w[tenant_id service_principal_secret]) }
  it { is_expected.to run.with_params('service_principal_certificate', all.merge('service_principal_certificate' => nil)).and_return(['service_principal_certificate']) }
  it { is_expected.to run.with_params('access_token', { 'tenant_id' => nil }).and_return(['access_token']) }
end
