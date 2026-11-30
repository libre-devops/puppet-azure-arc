# frozen_string_literal: true

require 'spec_helper'
require 'puppet_x/azure_arc/azcmagent'

describe PuppetX::AzureArc::Azcmagent do
  def output(text, status)
    Puppet::Util::Execution::ProcessOutput.new(text, status)
  end

  it 'reads the local settings by name' do
    json = '{"LocalSettings":[{"Key":"config.mode","Value":"full"},{"Key":"extensions.allowlist","Value":["A/B"]}]}'
    allow(Puppet::Util::Execution).to receive(:execute).with([described_class::BINARY, 'config', 'list', '--json'], failonfail: false, combine: false).and_return(output(json, 0))
    expect(described_class.local_settings).to eq('config.mode' => 'full', 'extensions.allowlist' => ['A/B'])
  end

  it "fails with the agent's own message when it reports a failure" do
    json = '{"status":"failed","error":{"code":"AZCM0064","message":"Unable to establish communication with himds server"}}'
    allow(Puppet::Util::Execution).to receive(:execute).and_return(output(json, 0))
    expect { described_class.show }.to raise_error(Puppet::Error, %r{azcmagent show failed .*Unable to establish communication with himds server})
  end

  it 'fails with the error lines and the error code page' do
    log = "time=x level=info msg=\"Connecting\"\ntime=x level=fatal msg=\"AZCM0041: Failed to get an access token\"\n"
    allow(Puppet::Util::Execution).to receive(:execute).and_return(output(log, 1))
    expect { described_class.run('connect', '--config', '/x') }.to raise_error(Puppet::Error, %r{exit code 1: time=x level=fatal msg="AZCM0041.*aka\.ms/arc/azcmerror})
  end

  describe 'running with a config file' do
    it 'writes the arguments and files only root can read, and deletes them afterwards' do
      seen = {}
      allow(described_class).to receive(:run) do |command, flag, path|
        dir = File.dirname(path)
        seen = {
          command: command, flag: flag, arguments: JSON.parse(File.read(path)),
          dir_mode: File.stat(dir).mode & 0o777, file_mode: File.stat(path).mode & 0o777,
          certificate_mode: File.stat(File.join(dir, 'certificate.pem')).mode & 0o777, dir: dir,
        }
      end
      described_class.with_config('connect', { 'location' => 'uksouth' }, { 'certificate.pem' => 'PEM' }) do |dir, arguments|
        arguments.merge('service-principal-cert' => File.join(dir, 'certificate.pem'))
      end
      expect(seen).to include(command: 'connect', flag: '--config', dir_mode: 0o700, file_mode: 0o600, certificate_mode: 0o600)
      expect(seen[:arguments]).to eq('location' => 'uksouth', 'service-principal-cert' => File.join(seen[:dir], 'certificate.pem'))
      expect(File).not_to exist(seen[:dir])
    end

    it 'deletes the directory when azcmagent fails' do
      dir = nil
      allow(described_class).to receive(:run) do |_command, _flag, path|
        dir = File.dirname(path)
        raise Puppet::Error, 'azcmagent connect failed'
      end
      expect { described_class.with_config('connect', {}) }.to raise_error(Puppet::Error)
      expect(File).not_to exist(dir)
    end
  end
end
