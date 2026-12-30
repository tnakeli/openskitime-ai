# OpenSkiTime AI

Use a local AI client with the [OpenSkiTime desktop](https://github.com/tnakeli/OpenSkiTime) on Windows. The desktop stays open and owns the race. Its command line and MCP server ship with the application. This repository provides instructions and client packages.

**Requires OpenSkiTime 0.8.0 or later.** [Download OpenSkiTime for Windows](https://openskiti.me/download/) and follow the [CLI and MCP setup guide](https://openskiti.me/ai/). Start with read access to a practice race.

## Get started

**Codex and Claude Code use the CLI by default.** Open OpenSkiTime. Under **Settings → AI control**, select **Use pseudonyms** first if you want to hide names and clubs, then **Allow read access**. In a conversation with shell access, say

> Set up OpenSkiTime AI from github.com/tnakeli/openskitime-ai.

The assistant keeps a full copy of these [instructions](skills/openskitime-setup/SKILL.md) under %LOCALAPPDATA%\OpenSkiTime\AI, checks the connection and installs seven skills. Repeat the same request to check for updates before race day. The installed instructions work offline. Your AI provider may still need an internet connection. You can continue in the same conversation. Try “Which OpenSkiTime window are you connected to, and what access do you have?” To use MCP in either client, [request it explicitly](#optional-mcp-for-codex-and-claude-code).

For **Claude Desktop**, download `openskitime.mcpb` from [Releases](https://github.com/tnakeli/openskitime-ai/releases), open it in Claude Desktop and review the local extension before installing. The extension expects the default Windows install location. It supplies MCP tools. The seven workflow skills are for shell clients. For a custom location, configure your client with the absolute path of the installed `Cli\openskitime.exe` and the single argument `mcp` over stdio.

For **ChatGPT users**, use Codex. Ordinary chat support for a local server has not been verified.

## Privacy and control

The local connection runs as your Windows user. Tools can read personal race data, audit history and local paths. Your AI client may send this information to its provider. You are responsible for permission to share it. Check the client's settings, use a synthetic event for practice and switch off access when finished. Keep credentials and service addresses in OpenSkiTime.

Select **Use pseudonyms** under **Settings → AI control** before allowing access to hide competitor and club names from local control replies. Select a saved competitor in the desktop to copy the aliases. An alias follows its competitor through edits and bib changes. The window forgets the mapping when the event closes or changes. Switching this setting changes the window ID. The assistant checks the active mode on connection. If the mode is missing, protection is unverified.

Approvals and generated documents contain real information. Use local import and PDF tools to keep source rows and documents on the computer. You may instead give your assistant a spreadsheet or PDF directly and enter data from it. That file, anything the assistant already saw and access through other tools are outside this protection. Bibs and results can still identify people.

**Allow changes** is a separate choice. Leave optional approvals enabled while learning. Before approving, check the exact event, target and action. Rejection stops that request. Sending an official timing report always requires your verification and certification in the desktop. If an outcome is uncertain, check the original request in the same event. Do not send it again.

Try “Show the missing race information”, “Explain why bib 12 has no finish time” or “Prepare a start list preview and wait”. Rankings during capture are provisional. Leave Timing yourself if a competitor is on course.

## Install from a local checkout

Save and review the official [sync.ps1](https://raw.githubusercontent.com/tnakeli/openskitime-ai/main/sync.ps1) file. In PowerShell, run `.\sync.ps1` to clone the companion repository into %LOCALAPPDATA%\OpenSkiTime\AI\openskitime-ai. Run it again to fast-forward a clean copy of main. A different origin, branch, local commits or edits stop the update.

Without Git, download [main.zip](https://github.com/tnakeli/openskitime-ai/archive/refs/heads/main.zip) and run `.\sync.ps1 -Archive .\main.zip`. Each ZIP gets a new directory so earlier copies stay intact. For offline setup, use the directory from your last successful download.

Open the directory printed by the script. Review the files and run one command in PowerShell.

```powershell
.\setup.ps1 -Client Codex
.\setup.ps1 -Client ClaudeCode
```

With a custom installation, add `-Executable 'D:\OpenSkiTime\Cli\openskitime.exe'`. With several running windows, use `openskitime instances` and add `-Instance` followed by the chosen UUID. The choice verifies that window during setup. Select the intended instance again when working with multiple windows.

The script checks access with `openskitime doctor`, installs the skills in the selected client’s profile and verifies the connection again. It remembers the executable in `skills/openskitime-setup/cli-path.txt` for future conversations. This also works without a separate Codex or Claude command on PATH. The default install leaves MCP servers and desktop permissions unchanged.

Setup updates recognised versions and saves copies under openskitime-ai\versions in your client profile. It lists any edited or unknown skills it preserved, including copies from before version tracking. A customised setup skill can still tell the assistant to check the connection only. In that case, the commands above update recognised skills while leaving your own versions intact. Compare preserved files with the downloaded copies before adopting changes. A different saved CLI path stops setup for review.

## Optional MCP for Codex and Claude Code

If you want MCP, add `-EnableMcp` to the same setup command. This requires the client’s command-line tool. Setup checks the user-level `openskitime` server and registers the local executable over stdio if needed. A conflicting registration stops this optional step.

Your client can still restrict servers for an individual project. In Claude Code, run `claude mcp list` in the project where you plan to work. A “Not checked” result means the connection still needs verification. Check the window ID and access with the `status` tool in a new conversation before working with a race.

To disconnect, turn off access in the desktop. If you opted into MCP, remove the registration with `codex mcp remove openskitime` or `claude mcp remove openskitime --scope user`. The skills are in the client's skills directory under the configured Codex or Claude home, normally `~/.codex/skills` or `~/.claude/skills`. Remove only the seven `openskitime-*` directories installed here after checking for local edits.

## Optional MCP plugins

Choose either the setup script or a plugin to avoid duplicate tools. Workflows invoked through a plugin use its MCP tools directly, without a saved CLI path. The [Claude Code plugin](https://code.claude.com/docs/en/plugins/manifest-reference) targets the default installation. Add the marketplace `tnakeli/openskitime-ai` and install `openskitime@openskitime-ai` in Claude Code.

To build a [local Codex plugin](https://developers.openai.com/plugins/build/plugins) with the absolute path of your installed server, use the commands below. The generated folder contains a machine-specific `mcp.json`. Keep it local. Use a new destination with `-Destination` if you need to build another copy.

```powershell
$marketplace = .\scripts\build-codex.ps1
codex plugin marketplace add $marketplace
codex plugin add openskitime@openskitime-ai
```

## Compatibility checks

See [client evaluation cases](evals/README.md). Run `node --test` and `node scripts/check-catalogue.mjs <path-to-openskitime.exe>` with Node.js 24. The check queries the CLI catalogue and the MCP tool list in an isolated data folder. It works without a running event. CI checks the minimum and latest stable desktop tags and the development branch. Before the first supported release it checks the development branch alone.

On Windows with both client CLIs and PowerShell 7.6 or newer, run `pwsh -NoProfile -File tests/client-install.ps1 -Application <path-to-OpenSkiTime-checkout>` after a Release build of the application and its core tests. It checks offline ZIP installation without Git or client commands on PATH, seven customised legacy skills, repeat installation, MCP opt-in and preservation of edited skills, executable paths and conflicting server entries using temporary profiles, a real control pipe and synthetic status data. It also runs Windows PowerShell 5.1 with captured output to check a successful installation, a missing desktop and an incompatible protocol.

Build and check the [Claude Desktop extension](https://github.com/modelcontextprotocol/mcpb/blob/main/MANIFEST.md) on Windows. Use the CLI from a clean application build. The check copies its output folder to a temporary installation, unpacks the archive, resolves the launch command with the MCPB SDK and requests the MCP tool list.

```powershell
npm install --ignore-scripts --no-save --no-package-lock --no-audit --no-fund @anthropic-ai/mcpb@2.1.2
npm exec -- mcpb pack claude-desktop openskitime.mcpb
node scripts/check-extension.mjs <path-to-built-openskitime.exe> openskitime.mcpb
```

Run the client checks in Claude Desktop before releasing the package.
