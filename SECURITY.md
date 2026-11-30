# Security policy

## Reporting a vulnerability

Report vulnerabilities in this module privately, through [GitHub's private vulnerability reporting](https://github.com/libre-devops/puppet-azure-arc/security/advisories/new). Do not open a public issue.

Vulnerabilities in the Azure Connected Machine agent itself go to the [Microsoft Security Response Center](https://msrc.microsoft.com/report).

## What the module handles that is sensitive

- **Onboarding credentials.** The service principal secret, certificate or access token reaches `azcmagent` only in a file in a new root-only temporary directory, which the provider deletes straight after `azcmagent connect` or `azcmagent disconnect`, whether the command worked or not. They are never on a command line, so they never show in a process list or shell history. The class takes them as `Sensitive`, and the module's Hiera data converts them to `Sensitive` from any backend, so they never show in reports, logs or catalogue diffs.
- **The service principal.** Give it the Azure Connected Machine Onboarding role on the resource groups it onboards to, and nothing else. Microsoft recommends a service principal dedicated to onboarding, and certificates over secrets.
- **Signing keys.** The repository and Microsoft's public keys come from `libredevops-packages_microsoft_com`, which ships them and checks their fingerprints.
- **Releases.** Tags are signed, and the Forge archive is built and published by CI from the tagged commit.
