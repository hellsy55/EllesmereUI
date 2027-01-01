# Cloud task preflight

## Entry and branch safety

Confirm Codex Cloud through trusted session metadata and reuse the verified maintenance context. In the prepared EllesmereUI-12.2 profile expect `/workspace/EllesmereUI` and `https://github.com/hellsy55/EllesmereUI.git`. Treat a mismatch as a prerequisite issue. Inspect the actual restored state. A moving environment source ref does not refresh a published filesystem snapshot.

A prepared snapshot is the filesystem accepted at environment publication.
The restored checkout is the state received by this task. Its stored
remote-tracking refs show the last recorded refresh. A remote SHA observation
or an authorized refresh establishes remote state only at that observation.
Instructions are loaded only when actually read from the verified checkout.

An older snapshot may lack this file and the root route to it. If the task
detects this or cannot establish current required guidance, report the
bootstrap gap and stop the affected workflow. Resolve the starting point as a
separately authorized operation on the complete verified revision. Do not
copy individual instruction files or assume a GitHub publication refreshes the
environment filesystem. In an authorized fresh-session test, verify the
restored revision, required blobs and actual direct reads without relying on the
environment startup skill.

Preserve managed `work`, all existing operational and recovery branches, unique commits, index, edits and pending operations. Never reset, force-update, rename, delete or move managed work during preparation. A clean worktree alone does not establish ancestry. Obtain explicit authorization for a concrete change in starting point if the task requires one. Stop before unsafe checkout or preparation, including unaccounted changes, pending operation or unexplained divergence. If platform constraints prevent a needed switch, stop and report the final branch and exact limitation. Use no substitute mappings or worktrees. Worktree creation requires an explicit request.

Read-only work inspects only within user scope. Startup grants no fetch, branch creation, checkout, edits or remote writes. Preserve network/proxy configuration, persistent fetch configuration, tracking, global Git settings and published history. Independent Upstream Testing, PR Sandbox Testing and PR implementation use their own reference selection, isolation and approvals. Do not normalize their targets to Retail.

## Normal update preparation

Use only after explicit normal-update scope and mode selection. Verify the upstream URL `https://github.com/EllesmereGaming/EllesmereUI.git`. Handle a missing remote under [eui-update](../skills/eui-update/SKILL.md) with its runtime gate. Stop on a wrong existing URL.

Inspect configured fetch mappings and successful refreshes in this execution. Refresh origin main/new-features and upstream main for Retail. Include origin 12.2-PTR-features for PTR or Both. Reuse an adequate refresh already completed within scope. For uncovered refs use `git fetch --quiet --no-tags --refmap= <remote> <explicit-refspecs>`. The empty refmap keeps configured mappings from adding destinations or force behavior. Select only the uncovered mappings below. Retain the verified snapshot unless evidence invalidates it.

Origin: `refs/heads/main:refs/remotes/origin/main`, `refs/heads/new-features:refs/remotes/origin/new-features`, and for PTR/Both `refs/heads/12.2-PTR-features:refs/remotes/origin/12.2-PTR-features`. Upstream: `refs/heads/main:refs/remotes/upstream/main`. Never use force. Stop on fetch errors, rejected updates, missing refs, insufficient history or unexplained divergence. Obtain any necessary history within authorized scope.

With verified refs, compare the checkout's required guidance against the published Retail blobs when needed for the task. Include AGENTS.md, eui-update, python-runtime, this reference and each applicable skill/reference. For an incoming integration or correction, include the [impact review](upstream-feature-impact-review.md) and [decision record](semantic-decisions.md); load both and inspect branch-specific decisions from the frozen histories. Use native blob identities and inspect differing content. Read applicable target instructions again at transitions. Missing published guidance or a missing/materially obsolete checkout file blocks the affected workflow. Report paths, differences and the concrete recovery that needs authorization. Never copy individual guidance files or reset work to repair it. An audit may compare refs it can already verify and report freshness unproven when necessary.

Keep the skill's ordering. Freeze the release before branch mutation, use verified origin refs for provisional ancestry and scope checks, record immutable selected delivery bases and complete branch-specific runtime and pre-integration gates. Respect the PTR-only Retail approval when Retail would change, including fast-forward, correction or publication. Main mirror synchronization alone requires no separate Retail approval. When an operational local branch is absent and needed, confirm its published source is eligible and all applicable authorization and preflight gates have passed. Then run `git branch --no-track <branch> refs/remotes/origin/<branch>` for that exact verified branch. Creation grants only preparation. Do not create PTR for Retail. Always determine that a workflow switch is compatible with managed work before switching. Continue with eui-update and the delivery base checkpoint below.

## Freeze delivery bases

Before the first branch mutation, freeze the full SHA of the verified
committed starting state for each selected installable destination, including
a verified origin ref used as a provisional starting point. Keep Retail and
XPTR independent. Record the full and short SHA, subject and addon version
when safely determinable. A mirror or auxiliary state cannot replace a delivery base.
Preserve the base through fast-forwards, merges, corrections and library
work. Defer [Cloud delivery](cloud-update-delivery.md) and the applicable ZIP
sections to the completion gate. Testing and direct PR entry points keep
their own bases and delivery rules.

## Cloud RTK details

Follow the shared RTK policy after the applicable checkpoints. Verify the active executable with `command -v rtk`, version and provisioning evidence. The prepared profile pins RTK 1.3.0 OSS with SHA-256 `910c6656f8a6e1d06cf9c23d1722b38e2fa384b2e131daf7003723644c17464f`. When PATH has no candidate, check the provisioned `/home/agent/.local/bin/rtk`. The setup cache under `/workspace/.onboarding/rtk/1.3.0-oss` holds verification artifacts and any verified backup. Use the installed executable only after verification. The cache is not an executable fallback. Neither the cache nor the helper is required for project work. If missing, mismatched or insufficient, use native commands. Never install, upgrade or change RTK, hooks, rewriting, persistent PATH or settings during routine tasks. Detect command interception through evidence.

Resolve trusted absolute native Git. After the applicable Python gate, prefer direct subprocess invocation with an explicit argument vector and shell=False when collecting critical evidence through Python. Verify exit code and both streams. Disable external diff and text conversion as applicable. Check display completeness. Capture and read all necessary ordered segments outside the checkout if needed. Stop the affected decision if complete evidence cannot be obtained. Environment variables alone cannot establish native execution.

Respect the configured RTK_DB_PATH where available. Check existing state before baseline/reporting, use supported options only, inspect attribution read-only if needed, and avoid report-only DB creation, migration or initialization. Treat cross-task persistence as unverified. Check the baseline before the first genuinely needed eligible read and use RTK for that read and subsequent eligible reads under the shared policy. Capture final supported counters after the last eligible operation. Attribute savings to the task from distinct records matched to its actual invocations, using command, working directory, time and record or session IDs where available. Global counters alone cannot establish attribution.

In the Token Savings report, separate attributable executions with positive reduction, executions with no reduction (including increases), passthrough and executions without usable metrics. Exclude diagnostics, ambiguous records, duplicates and improperly filtered evidence. For the attributable measured set, report estimated input and output tokens, absolute savings (input minus output) and percentage savings (absolute savings divided by input, or not applicable for zero input). Include valid measured commands with zero or negative savings and disclose partial coverage. If attribution is unavailable, give the reason under the project reporting rule.

## Optional stable release notification

Run only for an eligible Cloud task permitting HTTPS and private state. Skip strictly read-only or offline work. Run only after identification, instructions, workflow selection, preliminary checkpoints and official frozen Python preflight. Reuse existing Python and Lua decisions without advancing any gate or discovering Lua for this check. Verify the existing regular, owned, nonsymlink helper at `/workspace/.onboarding/rtk-release-check/check.py`. If missing or unsafe, mark unavailable and continue.

In the main task set `rtk_release_check_attempted=true` before the first attempt. Run the helper with frozen Python as follows: `<python_runtime> -B /workspace/.onboarding/rtk-release-check/check.py --new-context`, then once with `--context <exact-returned-path>`. Retain the private task-local path, structured result and exact notification across compaction/resume. Skip on uncertain prior state, failure or unsafe context. Treat the returned directory as task-local bookkeeping. Never recreate a context to retry, use another task's path or run in subagents.

A context permits at most one attempt including failure. The helper may reuse validated cache younger than 24 hours. Cross-task persistence is unproven. A failed cache write does not invalidate a confirmed result. Do not change Git, RTK, hooks, telemetry, PATH or network settings for the check.

For verified `status=update_available` with `should_notify=true`, send one short Portuguese intermediate notice with installed and newer stable versions and the validated official URL. Say that no update was installed and installation requires explicit separate authorization. Repeat the exact notice in the final report without a second query. Fixtures never establish real releases. `no_update` needs no notice. `unavailable` is inconclusive. Continue the authorized workflow without another checkpoint for notification. Tool installation, installer changes and publication require separate authorization.
