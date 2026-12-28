---
name: openskitime-troubleshoot
description: Diagnose OpenSkiTime connection failures, blocked or uncertain requests, missing timing data and storage warnings.
---

# Recover safely

Check **pseudonymised** in `status` or `app.status` for the selected window before using race data. If missing, protection is unverified. When true, use only app-issued aliases for existing people and clubs. Never recover hidden data or change the setting. With several windows, ask the operator for the Instance ID under Settings → AI control before reading any race. A mode change renews that ID. A closed or switched event invalidates its aliases. Ask for the new selection instead of probing other windows.

Start with `openskitime doctor` or the MCP tool `status`. If no window answers, check that the desktop is open, the operator enabled read access and both processes run as the same local user. After an application upgrade restart the MCP client. With several windows use `openskitime instances` and explicitly select the intended instance.

- If blocked, inspect `app.status` for read-only access, open editors, pending approvals and storage warnings. Leave access changes to the operator. On conflict read the current state and compare it with the original goal before proceeding.
- If input is pending, keep the application open. Check storage before `timing.retry-storage`. Inspect `devices.list` and `timing.state` before reconnecting. Never restart capture to clear a warning or leave Timing with anyone on course.
- For a missing time inspect `timing.timestamps`, `timing.competitor` and `timing.history`. Report what the stored evidence establishes. Never guess a time or bib.
- For a disputed change use `audit.search` and `audit.show` in the original event. Check the original request ID and preserve the history. Use `find_command` or `openskitime describe` to check recovery commands. Avoid exposing personal race data or credentials in diagnostics.

For `approval_required`, tell the operator exactly what to approve in the OpenSkiTime window, then wait using `wait_for_approval` or `requests.wait` with that ID. Respect a rejection. Never work around approval. On `outcome_unknown`, check that same ID and the saved outcome. Never send the action again.
