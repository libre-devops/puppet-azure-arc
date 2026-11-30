# frozen_string_literal: true

require_relative '../../../puppet_x/azure_arc/azcmagent'

Puppet::Type.type(:azure_arc_connection).provide(:azcmagent) do
  desc <<~DOC
    Reads the connection with `azcmagent show`, and connects and disconnects with
    `azcmagent connect --config` and `azcmagent disconnect --config`, the credentials in a
    root-only file that is deleted afterwards.
  DOC

  confine kernel: 'Linux'
  defaultfor kernel: 'Linux'

  def exists?
    !status['resourceId'].to_s.empty?
  end

  def create
    connect
  end

  def destroy
    disconnect
  end

  PuppetX::AzureArc::Azcmagent::TARGET_FIELDS.each do |property, field|
    define_method(property) { status[field].to_s }

    # A target that differs means a server connected somewhere else.
    define_method(:"#{property}=") { |_value| move }
  end

  # Moves the server once every property that differs has been seen.
  def flush
    return unless @move

    disconnect
    connect
    @move = false
  end

  private

  def status
    @status ||= PuppetX::AzureArc::Azcmagent.installed? ? PuppetX::AzureArc::Azcmagent.show : {}
  end

  def move
    unless resource[:reconnect]
      raise Puppet::Error, "This server is already connected as #{status['resourceId']}, which is not the target in the parameters. " \
                           'Set reconnect to true to disconnect it and connect it to the target, or disconnect it first.'
    end
    @move = true
  end

  def connect
    target = {
      'tenant-id' => resource[:tenant_id],
      'subscription-id' => resource[:subscription_id],
      'resource-group' => resource[:resource_group],
      'location' => resource[:location],
      'cloud' => resource[:cloud] || 'AzureCloud',
      'resource-name' => resource[:resource_name],
      'tags' => tags_argument,
      'private-link-scope' => resource[:private_link_scope_id],
      'gateway-id' => resource[:gateway_id],
    }.reject { |_flag, value| value.nil? || value.to_s.empty? }
    PuppetX::AzureArc::Azcmagent.with_config('connect', target, certificate) { |dir, arguments| arguments.merge(credentials(dir)) }
    @status = nil
  end

  def disconnect
    if resource[:disconnect_local_only]
      PuppetX::AzureArc::Azcmagent.with_config('disconnect', { 'force-local-only' => true })
    else
      PuppetX::AzureArc::Azcmagent.with_config('disconnect', {}, certificate) { |dir, arguments| arguments.merge(credentials(dir)) }
    end
    @status = nil
  end

  def certificate
    (resource[:auth_method].to_s == 'service_principal_certificate') ? { 'certificate.pem' => resource[:service_principal_certificate].to_s } : {}
  end

  # The parameters each sign-in method needs.
  def needed_credentials(method)
    {
      'access_token' => [:access_token],
      'service_principal_certificate' => %i[tenant_id service_principal_id service_principal_certificate],
    }.fetch(method, %i[tenant_id service_principal_id service_principal_secret])
  end

  # azcmagent's sign-in arguments for the method, by flag name.
  def credentials(dir)
    method = resource[:auth_method].to_s
    missing = needed_credentials(method).select { |name| resource[name].to_s.empty? }
    raise Puppet::Error, "auth_method is #{method}, which needs #{missing.join(', ')}" unless missing.empty?

    service_principal = { 'service-principal-id' => resource[:service_principal_id], 'tenant-id' => resource[:tenant_id] }
    case method
    when 'access_token' then { 'access-token' => resource[:access_token] }
    when 'service_principal_certificate' then service_principal.merge('service-principal-cert' => File.join(dir, 'certificate.pem'))
    else service_principal.merge('service-principal-secret' => resource[:service_principal_secret])
    end
  end

  # Tags as azcmagent takes them: name=value pairs, a value with spaces in single quotes.
  def tags_argument
    (resource[:tags] || {}).sort.map { |tag, value| value.to_s.include?(' ') ? "#{tag}='#{value}'" : "#{tag}=#{value}" }.join(',')
  end
end
