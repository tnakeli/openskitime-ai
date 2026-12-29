---
name: openskitime-setup
description: Connect Codex, Claude Code or Claude Desktop to a locally installed OpenSkiTime desktop application and verify access.
---

# Set up OpenSkiTime AI

**Codex and Claude Code use the CLI by default.** Use the official `tnakeli/openskitime-ai` repository and the executable shipped with the desktop. Keep the event file local. Leave access preferences, approvals and credentials to the operator.

1. When invoked through the optional OpenSkiTime MCP plugin, verify `status` directly and skip CLI installation. For **Claude Desktop**, direct the operator to install the official Claude Desktop MCP extension, restart the client and verify the `status` tool. For **Codex or Claude Code**, continue with the local CLI.
2. Locate `openskitime.exe`. Check the installed `openskitime-setup/cli-path.txt` or `%LOCALAPPDATA%\Programs\OpenSkiTime\Cli\openskitime.exe`. Read a saved path with `$cli = Get-Content -LiteralPath $pathFile -Raw -Encoding UTF8`. For a development build, match the running desktop’s trusted checkout, build configuration and framework. For example, `src\OpenSkiTime.Desktop\bin\Debug\net10.0` pairs with `src\OpenSkiTime.Cli\bin\Debug\net10.0\openskitime.exe`. Ask for a custom path if needed.
3. Ask the operator to open OpenSkiTime if needed. Explain **Use pseudonyms** before asking them to select **Settings → AI control → Allow read access**. Use the resolved absolute path as `$cli` in PowerShell. Run `& $cli doctor --json`. For multiple windows use `openskitime instances`, let the operator select the window and keep its `--instance` ID on every call.
4. Keep a complete local copy of this companion repository under %LOCALAPPDATA%\OpenSkiTime\AI. On first setup, obtain and inspect [sync.ps1](https://raw.githubusercontent.com/tnakeli/openskitime-ai/main/sync.ps1) from the official repository. Run it as a file in PowerShell. Use the returned directory. On repeat setup run the local copy of sync.ps1 to check for updates. Never reset, clean or replace a modified checkout. Without Git, download the [official ZIP](https://github.com/tnakeli/openskitime-ai/archive/refs/heads/main.zip) and pass its path to sync.ps1 with -Archive. For an offline session use the existing trusted copy directly. No application source checkout is needed.
5. Inspect the local checkout and setup script before running it. In its root run `.\setup.ps1 -Client Codex -Executable $cli` or `.\setup.ps1 -Client ClaudeCode -Executable $cli`. Pass `-Instance` for a selected window. This checks access and installs seven skills. Report any preserved local edits by name and leave them intact. Keep existing servers.
6. Verify the selected window with `& $cli app status --json --instance $id` using the ID from doctor. Continue any requested work through this CLI in the same conversation. If the client has not loaded the new skills yet, read the relevant skill in the checkout.

**Optional MCP for shell clients.** Only if the operator asks for MCP, add `-EnableMcp` to the setup command. Verify `status` through the client, starting a new conversation if necessary. A successful CLI check alone does not confirm MCP access.

Check **pseudonymised** in `app.status` or the MCP tool `status` for the selected window before using race data. If missing, protection is unverified. When true, use only app-issued aliases for existing people and clubs. Never recover hidden data or change the setting. After connecting, report the mode for the selected instance. The connection check alone cannot confirm it.
