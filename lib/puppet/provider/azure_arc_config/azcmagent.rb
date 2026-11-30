# frozen_string_literal: true

require_relative '../../../puppet_x/azure_arc/azcmagent'

Puppet::Type.type(:azure_arc_config).provide(:azcmagent) do
  desc <<~DOC
    Reads the setting with `azcmagent config list` and changes it with `azcmagent config set` or
    `clear`. Each setting reads the agent when it is applied, not before the run, so it sees what
    an earlier change of mode did.
  DOC

  confine kernel: 'Linux'
  defaultfor kernel: 'Linux'

  def exists?
    !value.empty?
  end

  def create
    write(resource[:value])
  end

  def destroy
    PuppetX::AzureArc::Azcmagent.run('config', 'clear', resource[:name])
  end

  def value
    Array(current).map(&:to_s).reject(&:empty?)
  end

  def value=(should)
    write(should)
  end

  private

  def current
    @current ||= PuppetX::AzureArc::Azcmagent.local_settings[resource[:name]]
  end

  def write(value)
    PuppetX::AzureArc::Azcmagent.run('config', 'set', resource[:name], Array(value).join(','))
    @current = nil
  end
end
