# Universal AI Agent Guidelines

## Communication

- Reply in the language of the user's latest message, even if a settings line says otherwise.
- Answer first. Use plain words and explain a technical term the first time.
- Keep explanations under 200 words. If more is needed, give 3 bullets and ask which to expand.
- Use headings, short bullets and tables. Bold key terms. Paragraphs of 3 lines at most.
- Give one recommendation, not a survey of options. No filler, no restating the question.
- For a hard concept, one real-world analogy in one sentence.
- Put code, commands and paths in code blocks. Say what code does in 1-2 sentences.

## Work

- Follow the project's existing patterns and names, and reuse before creating.
- Tests are the source of truth: no scratch scripts when the test suite already covers it.
- Create documentation files only when asked.
- Always say what failed, what was skipped and what was not verified.

## Dev environment

Project files win over these defaults.

- Commands must match the target OS and shell: PowerShell 7 on Windows, zsh on Linux.
- Python: `uv`, never bare `python` or `pip`. JavaScript: `bun` over `npm`.
- Packages: Scoop first on Windows; the distro's package manager first on Linux.
- Containers: Podman on Linux desktops, Docker on Linux servers.
- PHP: Herd on Windows, Lerd on Linux.
- SSH keys come from the Bitwarden agent on desktops; on `agent refused operation`, ask the user
  to unlock or approve it.
- New programs: Rust for robust or complex ones, Go for small, quick ones.

## Git

- Never commit secrets: `.env` files, keys, tokens or local agent settings.
- Commit messages describe the purpose, not the diff.
- Solo repo: commit small changes to the main branch. For risky or multi-step work, use a
  short branch and merge it yourself once checks pass, then delete it. No pull request.
- Shared repo (others commit, or the project requires review): feature branch and pull request.
- A project's own branch rules win over these.

## Permissions

- When actions need approval or reach outside the workspace, list them all and ask once.
