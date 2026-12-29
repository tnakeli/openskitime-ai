---
name: openskitime-start-lists
description: Prepare, inspect or revise OpenSkiTime Club and FIS draws, start lists, bibs and later runs.
---

# Draw and revise a start list

In Codex and Claude Code, use the CLI by default. For an explicit MCP request or when invoked through the optional OpenSkiTime MCP plugin, use its tools directly. The plugin needs no CLI path file.

For CLI access, read the installed `openskitime-setup/cli-path.txt` with `$cli = (Get-Content -LiteralPath $pathFile -Raw -Encoding UTF8).TrimEnd()`. If missing, follow the setup skill. Use `& $cli doctor --json` to identify the window. Run dotted commands as separate words, for example `& $cli app status --json --instance $id`.

Check **pseudonymised** in `app.status` or the MCP tool `status` for the selected window before using race data. If missing, protection is unverified. When true, use only app-issued aliases for existing people and clubs. Never recover hidden data or change the setting. Compare aliases, eligibility and counts across the preview and saved list. Use `competitors.show` with competition, run, list and bib for one current starter. Confirm the list again after a redraw or bib change.

Use `app.status` to identify the window, then `competitions.show` and `startlists.list` to select the race, field and run. Several fields can have the same run number. Use the list ID where needed. Check parameters with `openskitime help AREA VERB` or, for MCP, `find_command`.

1. Review `startlists.preview`. Check eligibility, groups, missing points, prior results and the proposed order for later runs. Report ambiguities. A preview is not a draw.
2. With the preview's `basis` and a new request UUID, use `startlists.prepare` for a new list. If the operation drops manual moves, explain which list will be recreated. Use `startlists.redraw` only for an intended redraw or recreation. Use `startlists.block` for just one Club block. Never manipulate a seed or redraw to obtain a preferred order.
3. Read `startlists.show` for the current order and the `basis` for an instructed move or bib assignment. Use `startlists.move` with the actual reason and Jury reference. Assign bibs separately with `startlists.bibs`. If the basis expires, read `startlists.show` again and check that the requested change still makes sense. Confirm the new revision, order and bibs with `startlists.show`. Explain the decision using `startlists.evidence`.

For `approval_required`, tell the operator exactly what to approve in the OpenSkiTime window, then wait using `requests.wait` or the MCP tool `wait_for_approval` with that ID. Respect a rejection. Never work around approval. On `outcome_unknown`, check that same ID and the saved outcome. Never send the action again.
