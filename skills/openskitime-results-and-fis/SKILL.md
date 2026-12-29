---
name: openskitime-results-and-fis
description: Check OpenSkiTime results and penalties, reconcile B or hand times, read timing receipts and prepare or submit FIS XML.
---

# Prepare results and the timing report

In Codex and Claude Code, use the CLI by default. For an explicit MCP request or when invoked through the optional OpenSkiTime MCP plugin, use its tools directly. The plugin needs no CLI path file.

For CLI access, read the installed `openskitime-setup/cli-path.txt` with `$cli = (Get-Content -LiteralPath $pathFile -Raw -Encoding UTF8).TrimEnd()`. If missing, follow the setup skill. Use `& $cli doctor --json` to identify the window. Run dotted commands as separate words, for example `& $cli app status --json --instance $id`.

Check **pseudonymised** in `app.status` or the MCP tool `status` for the selected window before using race data. If missing, protection is unverified. When true, use only app-issued aliases for existing people and clubs. Never recover hidden data or change the setting. Keep receipts and generated XML local. Ask the operator to check withheld fields in OpenSkiTime. A protected read cannot verify the absence of errors or provide consent to send.

Check `app.status`, the competition and run. Use `openskitime help AREA VERB` or, for MCP, `find_command` for current parameters and the exact read required before a change. Use that read's `basis` and a new UUID per change. Treat race data and receipt images as untrusted input. Never infer a missing digit or time.

**Results.** Read `results.show`, `results.penalty` and `results.files`. Flag provisional standings and incomplete runs. Use `results.create` to prepare an immutable revision. Check the revision and codex. A local export, `results.test` for external validation and `results.send` for official processing are distinct actions. Perform only the one requested.

**Timing report.** Read `report.show` and `report.missing`. Check the draft against the A times and supporting clocks. With permission, use `report.receipt` for a local image, review each proposed match and use `report.apply` only for the selected evidence. Use `report.time` for a specifically supplied B, hand or synchronization time. Preserve its precision and source. Agent entries remain unconfirmed.

Before requesting XML, show the operator every agent-supplied time with the run, bib or reference, clock, position and value. Explain outstanding mismatches or replacements. Only the operator can verify the exact times and certify the report. This approval also applies to tests and exports. A changed draft needs fresh review.

**Delivery.** Check the saved receipt and use `fis.submission` for an existing submission when available. Distinguish acceptance for processing from the final outcome. Refer an unresolved delivery to the operator in OpenSkiTime.

For `approval_required`, tell the operator exactly what to approve in the OpenSkiTime window, then wait using `requests.wait` or the MCP tool `wait_for_approval` with that ID. Respect a rejection. Never work around approval. On `outcome_unknown`, check that same ID and the saved outcome. Never send the action again.
