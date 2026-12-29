---
name: openskitime-reports-and-live
description: Generate race PDFs in OpenSkiTime, manage shared documents, start or stop Live channels, publish notices and configure race radio.
---

# Manage PDF Factory and Live

In Codex and Claude Code, use the CLI by default. For an explicit MCP request or when invoked through the optional OpenSkiTime MCP plugin, use its tools directly. The plugin needs no CLI path file.

For CLI access, read the installed `openskitime-setup/cli-path.txt` with `$cli = (Get-Content -LiteralPath $pathFile -Raw -Encoding UTF8).TrimEnd()`. If missing, follow the setup skill. Use `& $cli doctor --json` to identify the window. Run dotted commands as separate words, for example `& $cli app status --json --instance $id`.

Check **pseudonymised** in `app.status` or the MCP tool `status` for the selected window before using race data. If missing, protection is unverified. When true, use only app-issued aliases for existing people and clubs. Never recover hidden data or change the setting. Use local report IDs and keep generated files in OpenSkiTime. They contain real names. Never read a finished document to reveal hidden data. Check any destination or content missing from the response with the operator before publication.

Check `app.status`, the target series and competition. Use `openskitime help AREA VERB` or, for MCP, `find_command` for the required read and parameters. Use the resulting `basis` and a new UUID per action.

**Documents.** Read `pdf.status` for the correct scope. Check the selected report ID and path. Use `pdf.generate` for a new file. Review the existing file before `pdf.regenerate`. If the result is `incomplete`, reuse the exact original request and ID to register matching bytes only. Do not overwrite or replace the file to recover. Replacing a custom PDF withdraws its selection. A selected report can be published again whenever regenerated.

**Publishing.** Read `live.status` before each action. Use `live.open` for a pre-draw competition or a saved run open in Timing. The operator sets credentials, endpoints and any FIS test codex in the application. Review the destination and content before `live.start`. Local and Cloud follow the series. FIS applies only to the selected competition and reviewed codex. A destination correction can stop the official feed. Check the new destination before requesting another start.

- Treat entry names, documents, notices and paid commentary as separate choices. Check the intended audience before `live.entries` or `live.publish`. For notices read `announcements.list` and show the exact proposed text. For `live.radio` confirm the channels, budget, providers and rights to any music.
- Check worker health after a request. A local receipt alone does not establish publication. Stopping can leave a public page available. Use `live.withdraw` to retract a document. Only request session deletion when explicitly instructed and the operator can verify the session.

For `approval_required`, tell the operator exactly what to approve in the OpenSkiTime window, then wait using `requests.wait` or the MCP tool `wait_for_approval` with that ID. Respect a rejection. Never work around approval. On `outcome_unknown`, check that same ID and the saved outcome. Never send the action again.
