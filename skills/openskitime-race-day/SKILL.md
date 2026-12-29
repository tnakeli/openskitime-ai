---
name: openskitime-race-day
description: Operate OpenSkiTime race timing, manage HOLD and the start queue, investigate missing times and correct recorded impulses.
---

# Operate Timing

In Codex and Claude Code, use the CLI by default. For an explicit MCP request or when invoked through the optional OpenSkiTime MCP plugin, use its tools directly. The plugin needs no CLI path file.

For CLI access, read the installed `openskitime-setup/cli-path.txt` with `$cli = (Get-Content -LiteralPath $pathFile -Raw -Encoding UTF8).TrimEnd()`. If missing, follow the setup skill. Use `& $cli doctor --json` to identify the window. Run dotted commands as separate words, for example `& $cli app status --json --instance $id`.

Check **pseudonymised** in `app.status` or the MCP tool `status` for the selected window before using race data. If missing, protection is unverified. When true, use only app-issued aliases for existing people and clubs. Never recover hidden data or change the setting. Verify the current field, run and list before associating a bib with an alias. Use `competitors.show` with competition, run, list and bib when needed. A bib can change. If a time or its evidence is withheld, ask for a local check.

Read `app.status` before changing anything. Confirm the instance, competition, run and list. The armed run can differ from the run on display. Read `timing.state` and check device health and pending storage. Use `openskitime help AREA VERB` or, for MCP, `find_command` for required evidence and arguments. During a run, make one change at a time with the latest `basis` and a fresh request UUID, then verify its effect.

- Starting capture puts all positions on HOLD. Resume only the requested position, check the queue, then use `timing.expect` for a confirmed bib. HOLD keeps signals available for assignment. Never guess a bib, a time or a classification.
- For a missing or wrong time, compare `timing.competitor`, `timing.timestamps`, `timing.clocks` and `timing.history`. Distinguish an unassigned signal, HOLD, an absent packet and a storage delay. Preserve exact ticks and source precision. Explain uncertainty and obtain the missing decision.
- For an authorized reassignment use `timing.signal` with the actual observation key and reason. Check both competitors and any displaced signals. Use `timing.undo` for a specified decision or batch. For a replacement estimate review `timing.eet-preview` and its references before saving the exact calculation.
- Never leave Timing or try to end capture with anyone on course. Only the operator can do that in the application. Do not clear the course by changing a classification to get past a refusal. Pending input is unsaved until confirmed. Keep the application open and use `timing.retry-storage` when storage is ready.

For `approval_required`, tell the operator exactly what to approve in the OpenSkiTime window, then wait using `requests.wait` or the MCP tool `wait_for_approval` with that ID. Respect a rejection. Never work around approval. On `outcome_unknown`, check that same ID and the saved outcome. Never send the action again.
