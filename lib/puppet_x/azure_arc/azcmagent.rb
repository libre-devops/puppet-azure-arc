# frozen_string_literal: true

require 'json'
require 'tmpdir'

module PuppetX
  module AzureArc
    # Runs the Azure Connected Machine agent's command line and reads what it reports.
    #
    # azcmagent prints JSON on standard output with --json and its log lines on standard error,
    # so only standard output is parsed. Credentials never go on its command line: they go into a
    # --config file in a new root-only directory, deleted straight after the command whether it
    # worked or not, as Microsoft recommends.
    module Azcmagent
      BINARY = '/opt/azcmagent/bin/azcmagent'

      # The fields of `azcmagent show --json` that say where a server is connected.
      TARGET_FIELDS = {
        tenant_id: 'tenantId',
        subscription_id: 'subscriptionId',
        resource_group: 'resourceGroup',
        location: 'location',
        cloud: 'cloud',
        resource_name: 'resourceName',
      }.freeze

      # Whether the agent is installed.
      def self.installed?
        File.executable?(BINARY)
      end

      # Runs azcmagent and returns its output, failing with the agent's own error lines.
      def self.run(*args)
        output = Puppet::Util::Execution.execute([BINARY, *args], failonfail: false, combine: true)
        return output if output.exitstatus.zero?

        raise Puppet::Error, "azcmagent #{args.first(2).join(' ')} failed with exit code #{output.exitstatus}: #{errors(output)}"
      end

      # Runs azcmagent with --json and returns what it printed, parsed.
      def self.json(*args)
        output = Puppet::Util::Execution.execute([BINARY, *args, '--json'], failonfail: false, combine: false)
        data = begin
          JSON.parse(output)
        rescue JSON::ParserError
          nil
        end
        unless output.exitstatus.zero? && data.is_a?(Hash) && data['status'] != 'failed'
          message = data.is_a?(Hash) ? data.dig('error', 'message') : output.to_s.strip
          raise Puppet::Error, "azcmagent #{args.join(' ')} failed with exit code #{output.exitstatus}: #{message}"
        end
        data
      end

      # `azcmagent show`: the agent's status and where it is connected.
      def self.show
        json('show')
      end

      # `azcmagent config list`: the local settings, by name. Lists are lists of strings, and
      # everything else a string ("true" and "false" for booleans).
      def self.local_settings
        json('config', 'list').fetch('LocalSettings', []).to_h { |setting| [setting['Key'], setting['Value']] }
      end

      # Runs `azcmagent <command> --config <file>` with the arguments in a root-only file, in a new
      # directory that is deleted afterwards. `files` are written into the same directory first,
      # such as a certificate, and the block, if given, gets the directory to name them in the
      # arguments.
      def self.with_config(command, arguments, files = {})
        Dir.mktmpdir('azure_arc.') do |dir|
          File.chmod(0o700, dir)
          files.each { |name, content| write_private(File.join(dir, name), content) }
          arguments = yield(dir, arguments) if block_given?
          config = File.join(dir, "#{command}.json")
          write_private(config, JSON.pretty_generate(arguments))
          run(command, '--config', config)
        end
      end

      # Writes a new file only its owner, root, can read.
      def self.write_private(path, content)
        File.open(path, File::WRONLY | File::CREAT | File::EXCL, 0o600) { |file| file.write(content) }
      end

      # The lines of azcmagent's output that say what went wrong.
      def self.errors(output)
        lines = output.to_s.lines.map(&:strip).grep(%r{AZCM|error|Error|fatal})
        message = lines.empty? ? output.to_s.strip : lines.join(' ')
        "#{message}. Error codes are explained at https://aka.ms/arc/azcmerror"
      end
    end
  end
end
