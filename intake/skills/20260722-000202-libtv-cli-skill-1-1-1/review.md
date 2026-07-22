# LibTV CLI Skill 1.1.1 Review

Status: reviewed for governed rebuild after explicit user installation request.

## Source

- URL: https://liblibai-web-static.liblib.cloud/cli/1.1.1/libtv-cli-skill.zip
- SHA-256: `8169fb0a24922da519e9d669aed6675b700a93c9aba9404198e3905554ea51e2`
- Activity channel `id=240` reported version `1.1.1` and the same Skill URL on 2026-07-22.

## Package Review

- 44 files, one root `SKILL.md`, documentation trees, and three installer scripts.
- No absolute paths, parent traversal, duplicate ZIP entries, embedded executable, DLL, MSI, or credential file.
- Windows installer downloads the platform binary from the LibLib CDN, installs it to `%USERPROFILE%\.libtv\libtv.exe`, and adds that directory to the user PATH.
- Login is a separate CLI action; the installer does not authenticate or read LibTV account credentials.

## Installation Boundary

The vendor installer does not verify a published checksum or Authenticode signature before copying the downloaded binary. For this installation, download the pinned `1.1.1` Windows archive separately, inspect its ZIP paths and executable metadata, then install the reviewed binary without piping remote code into PowerShell.

The candidate must be rebuilt on `skill/create/libtv-cli-*`; do not activate this intake package directly.
