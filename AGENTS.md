# AGENTS.md

Personal dotfiles for Linux, Termux and Windows. **This repository is public.**

## Never

- Commit secrets, hosts, IPs, or employer and client details. Private values go in git-ignored local files.
- Run `install.ps1` against the real home to test it. Use a throwaway `HOME` / `USERPROFILE`. The `shell` component relinks the real PowerShell profile even then.
- Overwrite a settings file an app owns: merge the keys of a `*.base.json` file instead.

## Installer

- `install.ps1` is one polyglot file: Bash first (up to `exit`), then PowerShell 5.1 and 7. Change both halves.
- Check the Bash half with `bash -n` on the lines up to `exit`, and PowerShell with its parser.
- `uak` pulls this repository and runs the installer.

## Agent guidelines

`slop/guidelines/AGENTS.md` is copied into each tool's global file, between `akrista` markers. This file is only for work on this repository.
