---
name: openskitime-setup
description: Connect Codex, Claude Code or Claude Desktop to a locally installed OpenSkiTime desktop application and verify access.
---

# Set up OpenSkiTime AI

Use the official `tnakeli/openskitime-ai` repository and the CLI shipped with the installed desktop. Setup is local. Do not transfer a race file, install a replacement server, edit access preferences or ask for passwords.

1. Identify the client the operator wants to connect. On Windows check the installed application's `Cli` folder for `openskitime.exe`. The usual path is `%LOCALAPPDATA%\Programs\OpenSkiTime\Cli\openskitime.exe`. Ask for a custom installation path only if discovery fails.
2. Ask the operator to start OpenSkiTime and select **Settings → AI control → Allow read access** if needed. Leave changes and approval settings to the operator. Run `openskitime doctor --json` using the resolved executable. For multiple windows list `openskitime instances`, let the operator identify the right one and pass its ID with `--instance`.
3. With a shell, inspect the official checkout and run `.\setup.ps1 -Client Codex` or `.\setup.ps1 -Client ClaudeCode` from its root in PowerShell. Add `-Executable` with the full installed path for a custom location and `-Instance` for the chosen window. The script registers the installed executable with the single argument `mcp` over stdio. Keep unrelated servers and existing custom skills intact. In a Claude Desktop chat without a shell, direct the operator to the release's OpenSkiTime desktop extension and have them install it in Claude Desktop.
4. Verify the registration and run `openskitime doctor` again. Check `status` through the newly registered tool when available. If a new conversation or restart is needed, say which part is verified and what remains. A successful CLI check alone does not confirm the client loaded the tools.
