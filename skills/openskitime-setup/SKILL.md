---
name: openskitime-setup
description: Set up or update OpenSkiTime AI for Codex or Claude Code, or connect Claude Desktop. Verify the selected window and access.
---

# Set up OpenSkiTime AI

**Codex and Claude Code use the CLI by default.** Use the official `tnakeli/openskitime-ai` repository and the executable shipped with the desktop. Keep the event file local. Leave access preferences, approvals and credentials to the operator.

1. When invoked through the optional OpenSkiTime MCP plugin, verify `status` directly and skip CLI installation. For **Claude Desktop**, direct the operator to install the official Claude Desktop MCP extension, restart the client and verify the `status` tool. For **Codex or Claude Code**, continue with the local CLI.
2. Locate `openskitime.exe`. Check the installed `openskitime-setup/cli-path.txt` or `%LOCALAPPDATA%\Programs\OpenSkiTime\Cli\openskitime.exe`. Read a saved path with `$cli = (Get-Content -LiteralPath $pathFile -Raw -Encoding UTF8).TrimEnd()`. For a development build, match the running desktop’s trusted checkout, build configuration and framework. For example, `src\OpenSkiTime.Desktop\bin\Debug\net10.0` pairs with `src\OpenSkiTime.Cli\bin\Debug\net10.0\openskitime.exe`. Ask for a custom path if needed.
3. Ask the operator to open OpenSkiTime if needed. Explain **Use pseudonyms** before asking them to select **Settings → AI control → Allow read access**. Use the resolved absolute path as `$cli` in PowerShell. Run `& $cli doctor --json`. For multiple windows use `openskitime instances`, let the operator select the window and keep its `--instance` ID on every call.
4. For an explicit setup or update request, get the full companion repository under %LOCALAPPDATA%\OpenSkiTime\AI. The desktop source is unnecessary.
   - With Git, inspect and run the official [sync.ps1](https://raw.githubusercontent.com/tnakeli/openskitime-ai/main/sync.ps1) file. On repeat setup run it again to update the clean local copy. Keep modified checkouts intact.
   - Without Git, download the [official ZIP](https://github.com/tnakeli/openskitime-ai/archive/refs/heads/main.zip) and pass its path to sync.ps1 with -Archive. Use the fresh directory returned by the script.
   - Offline, use the last trusted local copy. During ordinary race work use installed skills and the saved CLI directly. Skip downloads and installation.
5. Inspect the local checkout and setup script before running it. In its root run `.\setup.ps1 -Client Codex -Executable $cli` or `.\setup.ps1 -Client ClaudeCode -Executable $cli`. Pass `-Instance` for a selected window. This checks access and installs seven skills. Report preserved skills by name. An older customised setup skill can describe a connection check only. For a requested repository update use these installation instructions, keep the customised file intact and respect the operator’s preferences. Keep existing servers.
6. Verify the selected window with `& $cli app status --json --instance $id` using the ID from doctor. Continue any requested work through this CLI in the same conversation. If the client has not loaded the new skills yet, read the relevant skill in the checkout.

**Optional MCP for shell clients.** Only if the operator asks for MCP, add `-EnableMcp` to the setup command. Verify `status` through the client, starting a new conversation if necessary. A successful CLI check alone does not confirm MCP access.

Check **pseudonymised** in `app.status` or the MCP tool `status` for the selected window before using race data. If missing, protection is unverified. When true, use only app-issued aliases for existing people and clubs. Never recover hidden data or change the setting. After connecting, report the mode for the selected instance. The connection check alone cannot confirm it.
