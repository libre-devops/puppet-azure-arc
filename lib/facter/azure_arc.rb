# frozen_string_literal: true

require 'json'

# What the Azure Connected Machine agent reports, from `azcmagent show`: its status and version,
# and where the server is connected. Unset when the agent is not installed or cannot answer.
Facter.add(:azure_arc) do
  confine kernel: 'Linux'
  confine { File.executable?('/opt/azcmagent/bin/azcmagent') }

  setcode do
    output = Facter::Core::Execution.execute('/opt/azcmagent/bin/azcmagent show --json', on_fail: nil, timeout: 60)
    status = begin
      JSON.parse(output.to_s)
    rescue JSON::ParserError
      nil
    end
    next nil unless status.is_a?(Hash) && status['status'] != 'failed'

    {
      'status' => status['status'],
      'agent_version' => status['agentVersion'],
      'resource_id' => status['resourceId'],
      'resource_name' => status['resourceName'],
      'tenant_id' => status['tenantId'],
      'subscription_id' => status['subscriptionId'],
      'resource_group' => status['resourceGroup'],
      'location' => status['location'],
      'cloud' => status['cloud'],
      'last_heartbeat' => status['lastHeartbeat'],
    }.reject { |_name, value| value.nil? || value.to_s.empty? }
  end
end
