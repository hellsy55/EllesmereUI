---
name: eui-update
description: Run the EUI Retail, PTR, or Both update workflow for ordinary update/atualizar commands.
---

# EUI update

Follow the mode routed from `AGENTS.md`: Retail runs Sync A; PTR runs Sync A then Sync B; Both runs Sync A then Sync B. Keep branch, local installation, and triggered library scopes separate. Account for uncommitted changes before switching branches. Verify that `upstream` points to `https://github.com/EllesmereGaming/EllesmereUI.git` and `origin` to the user's fork; add a missing `upstream` and verify it before continuing.

For PTR-only requests, retain the Sync A prerequisite but do not infer authorization to update Retail. Establish read-only whether Sync A would change Retail (including fast-forward from origin or publication). If so and that scope is not already explicitly authorized in the current conversation, explain the prerequisite and request explicit authorization before mutation; pause until authorized. Reuse existing authorization without asking again. If Retail needs no change, continue normally to Sync B. Do not silently skip required Retail synchronization or merge upstream directly into PTR. Retail and Both requests authorize their normal synchronization scopes; all existing human checkpoints still apply.

## Continuity across checkpoints

Keep the selected mode, frozen refs and runtimes, approved decisions, completed stages, pending checks, and next checkpoint in task context across replies and context compaction. After an approval or other required choice, resume at that checkpoint and continue until the next genuine blocker or required human decision. Follow the [conflict procedure](../../references/merge-conflicts.md) through validation and staged review after an authorized resolution.

In Both mode, after authorized Retail publication proceed directly to prepare and validate PTR. Obtain its own approval when it needs a commit and continue after that approval to publication and the single local install checkpoint. A follow-up fix or feature within the active Both task inherits both destinations unless the user narrows or replaces the scope. Integrate a shared change into Retail first and carry it to PTR through Sync B with its own validation and approvals. If the change was already published to PTR first, apply the reviewed change to Retail with the normal separate approval and account for the existing PTR implementation when reconciling ancestry. Never rewrite published commits. Report both branch outcomes and any pending installation before calling the task complete.

When a follow-up includes local ZIP delivery, apply the [incremental ZIP workflow](../../references/incremental-zip-delivery.md) to each applicable branch and retain its own verified delivery base.

## Compact preflight and fetch

At workflow entry, initialize or reuse the root and environment in the shared [maintenance context](../../references/python-runtime.md). Resolve and freeze `python_runtime` before the first mutation or Python helper, whichever comes first; discover optional capabilities only when needed and cache them. Preflight failure ends the workflow before any branch changes or install checkpoint. All Python helpers below use its frozen `python_runtime`, including any accepted library stage; do not repeat environment, root, runtime, or capability discovery between stages or branches.

Use `git status --porcelain=v1 -uall` once before mutations, `git branch --show-current`, and `git rev-parse` for relevant refs. Preserve preexisting changes. Plan a single refresh and reuse the resulting snapshot. In confirmed Cloud, follow the [Cloud task preflight](../../references/cloud-task-preflight.md) for mode-scoped refresh and published-instruction verification. In other environments, fetch upstream once per execution, quietly, and fetch origin in the same invocation when possible (`git fetch --quiet --multiple upstream origin`). Do not print fetch progress or raw command output unless an error needs explanation. Refresh status only after an operation that could change the working tree. Use `git merge-base --is-ancestor`, `git rev-list --count`, and `git diff --name-only` or `--name-status` rather than a full log or diff for initial decisions.

Before any checkout or merge, compare ancestry. If the planned sync needs a new merge commit or manifest correction commit, resolve and freeze `lua_runtime` through the shared maintenance context before the first branch mutation of that execution. Read-only checks establish this need; inspect incoming manifests in an isolated copy with the explicit destination when a fast-forward is possible. A clean fast-forward skips compiler discovery only if destination manifest validation also passes. Reuse the pinned compiler for guardrails before each approved commit. If the source is already an ancestor of the destination, skip the merge, but still perform the manifest checkpoint below. Do not run a merge merely to get `Already up to date`. If refs diverge unexpectedly, stop for the applicable human conflict/branch decision; never overwrite commits. Report `main` before Retail, even for a no-op.

After the single successful fetch, retain a compact per-operation record: source/destination refs and SHAs, ancestry, and incoming count. If incoming exists, add the merge bases, changed paths/name-status, and prior source state as required by the semantic audit. `merge-base --is-ancestor` exit 0 proves ancestry, exit 1 means non-ancestry, and any other exit is an error; missing refs, failed fetches, and failed comparisons must never become no-op results. A true no-op skips integration diffs, merge and sync commits, but still validates manifests before publication and proceeds to the mode's remaining stages and checkpoints. A manifest repair follows the controlled correction path below and requires a scoped final semantic check. Refresh only facts affected by an actual mutation; do not fetch again without a specific reason that invalidates the snapshot.

In confirmed Cloud, capture the selected immutable bases before branch
mutation through [Cloud preflight](../../references/cloud-task-preflight.md#freeze-delivery-bases).
Read the delivery procedure at its completion gate.

## Sync A: Retail from upstream

After the successful refresh and applicable Cloud instruction verification, and before creating or changing any branch (including `main` or fast-forwarding Retail from origin), run `<python_runtime> .tools/release_target.py`. Read its JSON and freeze `release_target` to the returned full `release_target` SHA for this execution. The helper scans fetched `upstream/main` in topological order and selects the first commit whose subject begins with the case-insensitive word `release` (the project's subjects are `Release v<version>`). It checks subjects only, not commit bodies or tags, and verifies ancestry. On failure or no identifiable release, stop before any branch mutation, explain the error, and never fall back to upstream HEAD or a tag. Use the same frozen SHA in every Retail upstream decision, incoming range, merge, risk review, and library classification.

When an operational local ref is absent in Cloud, use the verified origin ref for preliminary ancestry, authorization, immutable delivery bases and runtime planning. Check prospective Retail ancestry against the frozen release, including excluded post-release commits that the origin ref would introduce. Create only the necessary absent refs through the Cloud procedure after the applicable gates.

Report the latest release subject and short SHA, and the helper's count of post-release commits intentionally excluded, in Portuguese. Excluded commits do not mean an upstream update is available. `main` still mirrors full `upstream/main` below; its updates never imply a Retail update.

`main` mirrors `upstream/main`; never use `main` as a bridge to Retail. If `main` is behind `upstream/main`, check out `main`, fast-forward only, and push `origin main` only when the remote needs it. Check `origin/main` ancestry before pushing and stop on unexpected remote divergence. If local `main` diverges from upstream, stop and read [merge conflicts](../../references/merge-conflicts.md) before any resolution.

For `new-features`, first compare the local ref with fetched `origin/new-features`. Before fast-forwarding from origin, check whether `git rev-list new-features..origin/new-features` contains any SHA from `git rev-list <release_target>..upstream/main`; if so, stop for a human branch decision rather than automatically importing excluded upstream commits through origin. Fast-forward a behind local ref otherwise; stop on divergence for a human choice. Preserve existing Retail commits, including fork features/fixes after the release; do not reset or rewrite the branch to the release SHA. Before merging, record `base = git merge-base new-features <release_target>` and the exact incoming upstream range `base..<release_target>`. Count incoming commits with `git rev-list --count new-features..<release_target>`. Use `git merge-base --is-ancestor <release_target> new-features` for already-current status. If the release is already an ancestor of Retail, skip the upstream merge, create no upstream sync commit, and report that Retail is already current with the latest upstream release; still run the manifest checkpoint. Otherwise check out Retail, fast-forward to the release SHA if possible, or use `git merge --no-commit <release_target>` when a merge commit is required. Run the manifest checkpoint before staged review and the approved commit. Stop on a real conflict and read [merge conflicts](../../references/merge-conflicts.md); never resolve before the user's choice. Push Retail only after the checkpoint, and only if its ref changed or its remote is behind. Never merge `upstream/main` HEAD into Retail or use its ahead/behind counts to declare a Retail update available.

### Patch Notes release dates

Load and follow [official Patch Notes release dates](../../references/patch-note-dates.md)
after freezing the upstream release and before modifying any branch. Compare the
planned What's New inputs and run the official date preflight for exact new
versions. When a fast-forward needs date application or historical restoration,
resolve the Lua compiler before mutation for the possible correction commit.

After integration and approved conflict resolution, with no unmerged paths,
reuse preflight evidence and verify the actual integrated version-to-date mapping
before the manifest checkpoint, staged review or publication. Include date edits
in the pending merge commit, or in the approved correction commit after a
fast-forward. A Retail no-op does not query the site or backfill history.

## Sync B: PTR from Retail

Compare `12.2-PTR-features` with fetched `origin/12.2-PTR-features`; fast-forward a behind local ref and stop on divergence. If Retail is already an ancestor of PTR, skip the merge but still run the manifest checkpoint. Otherwise check out PTR, fast-forward if possible, or merge Retail with `--no-commit`. Run the manifest checkpoint for PTR on the integrated tree before staged review and the approved commit. The PTR tree must satisfy the explicit PTR policy, including when both targets use the same Interface ID. On conflict, stop and read [merge conflicts](../../references/merge-conflicts.md), using Retail as incoming. Push PTR only after the checkpoint, and only if its ref changed or its remote is behind. PTR mode does not install Retail or perform a Retail library check.

Always compare and merge the full `new-features` ref into PTR, never the upstream release SHA. In PTR and Both modes, continue to Sync B even when Sync A has no new release or is a Retail no-op: Retail-only features/fixes still propagate normally. The release limit applies only to upstream entering Retail.

When the incoming Retail delta touches What's New, verify that the integrated
PTR records retain Retail's confirmed dates by exact version and preserve
PTR-only customizations. Resolve disagreements through the existing impact
and conflict procedures. Sync B uses Retail's dates and does not query the site.

## Packaging integration gate (before any incoming branch mutation)

Follow [distribution integrity](../../references/distribution-integrity.md)
for the baseline, source removal audit and candidate on each maintained
destination. In Sync B validate the independent Retail source and XPTR
destination. Complete the baseline and removal audit before any affected
checkout or integration. Complete the candidate gate before staged review,
publication or completion, including no-ops and fast-forwards.

Before each eligible integration or fast-forward, including from fetched origin,
read [packaging integration](../../references/packaging-integration.md) in full
and follow it before checkout, fast-forward or merge of the affected destination,
in both Local and Cloud.

## Manifest checkpoint (Retail and PTR, including no-op)

Use the single policy in `.tools/toc_policy.json` and the commands documented in
[TOC compatibility](../../references/toc-compatibility.md). Never apply this fork
policy to `main`, change release selection, or normalize an unresolved index.
After a successful integration (including a fast-forward from origin), or after
the user's approved conflict resolution leaves no unmerged paths, run:

```text
<python_runtime> -B .tools/normalize_tocs.py fix --target <destination-branch>
<python_runtime> -B .tools/normalize_tocs.py check --target <destination-branch>
<python_runtime> -B .tools/tests/test_toc_policy.py
<python_runtime> -B .tools/options_layout.py --validate
<python_runtime> -B .tools/guardrails.py
git diff --check
```

Use `new-features` for Sync A and `12.2-PTR-features` for Sync B. Do not infer
the target from Interface values. Classify unknown manifests explicitly after
examining their loading behavior; duplicated headers, conflicting client metadata,
or unknown manifests stop the checkpoint without automatic repair.

On a source-ancestry no-op, first run `check` against the destination tree, using
an isolated copy and `--root` if it is not checked out. No drift means no edits or
commit. With drift, report the correction, resolve the compiler before mutation,
then check out that destination safely and follow `fix`, `check`, tests and
guardrails above. For PTR-only requests this does not grant permission to repair
Retail: retain the existing Sync A authorization check.

### Options layout checkpoint

In Local and Cloud, run the layout checkpoint above for every final Retail
and PTR candidate, including no-ops and fast-forwards, before staged review,
commit, publication or update completion. For an isolated candidate, use the
validators from the verified workflow checkout with
`--validate --root <candidate-tree>`. This is the same entry point used by
GitHub Actions. It runs the source scan, the Nameplates and options panel
navigation fixtures, and the semantic audit behavior examples against that
destination. Resolve fixture failures before publication, including stale
fixtures for functionality retired by an approved integration decision.
Keep the validators in both maintained branches through
Sync B. Use an existing Lua 5.1 interpreter (`lua5.1` on PATH or `LUA51` set to its
absolute path), or on Windows an existing Lua 5.1 DLL (`LUA51_DLL` or the
Warcraft Recorder location). Run `<python_runtime> -B .tools/options_layout.py --preflight`
before branch mutation.

The navigation fixture exercises module switches, selection of the active
page, explicit page requests, and fallback when an override session locks the
default page. If a panel integration removes or moves a local cache or shared
state, also audit its surviving reads and writes in the final candidate,
including unchanged callbacks. Compare the declaration's scope with those
call sites so an orphaned local does not silently become a global. If a panel
refactor changes the fixture's source boundaries, adapt the fixture while
retaining coverage of those navigation paths before accepting the candidate.

For integrations that change options builders or their shared layout helpers,
review the affected pages and related sections on the integrated destination.
Trace slot eligibility and order across the changed branches and helper calls.
Check all-present, all-absent and single-omission cases where they exist, plus
any mixed cases that change the row pairing or cross a section boundary. Use a
focused builder fixture when source inspection cannot establish the layout.
The source scan follows native row streams by parent across conditional blocks,
local row helpers and config aliases. It correlates supported conditions and
recognizes full-width rows, spacers, section headers and supported inline
content. It cannot resolve arbitrary WoW state, dynamic dispatch, cross-file
helpers or data-driven loop iterations. Use focused execution fixtures and
affected-page review for layout behavior that the scan cannot establish.
Preserve separate sections, intentional right-region content and native
full-width rows.

On a finding, identify the module, page, section, controls and triggering state.
Trace the cause and apply the smallest safe correction to the native builder in
the same update, preserving fork behavior. Rerun the layout checks and the
applicable technical validations on the corrected tree. Preserve the existing
human conflict and feature decisions. If a safe correction is ambiguous, stop
for the user's decision. A failed check, missing execution support or unresolved
regression blocks completion. For a fast-forward or no-op that needs correction,
use the existing correction-commit checkpoint before publication. If a library
stage changes the candidate tree, rerun the layout checks before its staged
review and publication.

Stage only intended integrated/corrected files. Show all four required staged
views, including the complete native diff, and wait for explicit approval
immediately before every commit. Include normalization in an already pending
merge commit; a fast-forward or no-op needing repair requires one approved
correction commit. Do not publish, install, or begin the dependent Sync B while
the correction is uncommitted or validation fails. After any accepted library
stage, recheck manifests before its final review and publication. Finish with a
read-only `check` on the exact final candidate and explicit destination. If it
reports drift, use the controlled correction path, then check the corrected
candidate again. Reuse a successful check only when it already covered that
exact final candidate, target, policy and validator.

## Mandatory semantic audit

Load the [impact review](../../references/upstream-feature-impact-review.md) and
[decision record](../../references/semantic-decisions.md) before an incoming
integration or correction. Run Stage A before checkout or mutation for each
incoming Retail or XPTR operation, including a separate origin fast-forward
when one precedes the planned sync. Apply Stage B whenever there is a material
functional decision. Keep the packaging gate and textual conflict checkpoint.
Apply the [patch-note history checkpoint](../../references/patch-note-history.md)
in Stage A and again on the final candidate, including clean integrations.
Use the packaging report for the required vendored external reconciliation
when the eligible delta changes a declaration in `.pkgmeta`, even if the user
declines the optional online library check.

Run the final semantic checkpoint on each actual integrated candidate after
approved resolutions and corrections, with the applicable technical checks
(including the [locale gate](../../../.github/VALIDATION.md#locale-gate-by-route) for affected inputs and Launcher requirements). Finish it
before staged review, commit approval, or publication, even when a clean merge
or fast-forward needs no new commit. Recheck candidate changes, including an
accepted library stage, at its own review gate. A later ancestry no-op does not
waive the audit of an earlier origin fast-forward. Carry the frozen evidence and
pending semantic decisions across pauses. Report the semantic outcome and limits
per destination before completion.

## Mode sequence and checkpoints

| Mode | Sync sequence |
| --- | --- |
| Retail | Sync A |
| PTR | Sync A, then Sync B |
| Both | Sync A, then Sync B |

After sync, publication and any applicable library stages, route completion
using the frozen environment. Present one local installation menu for the
active mode. The Retail prerequisite for PTR sync does not extend the
installation scope.

- `local_windows`: load [eui-install](../eui-install/SKILL.md) at the install
  checkpoint. Preserve its exact menu and authorization, including after a
  no-op or resolved conflict.
- `cloud`: intentionally skip the physical install checkpoint in every mode.
  Do not load the install skill or its operational reference, present a menu,
  ask about installation or local WoW destinations, or run installation,
  extraction, copying into game folders, or line-ending fixes. Proceed with any
  applicable [Cloud delivery](../../references/cloud-update-delivery.md) and
  the final report after the required validations and publication.
- `other`: skip physical installation and report the outcome. Use the shared
  preflight rules if an environment-specific action needs clarification.

## Event-driven external libraries

Ordinary updates do not load `eui-libs`, run the external version checker, ask about libraries, or mention them in the report. A clear user request to check libraries or update with libraries triggers the normal branch-scoped [eui-libs](../eui-libs/SKILL.md) stage after sync.

The other trigger is an upstream change in the exact incoming range recorded before Sync A. Run `<python_runtime> .tools/classify_library_range.py <base> <release_target>` only when Sync A has incoming commits. Post-release upstream changes and an already-incorporated release never trigger this check. This local-only command summarizes affected libraries using `.pkgmeta` externals, library directories, and library metadata; it does not query releases or vendor files. If it reports no library changes, continue silently. If it reports changes, summarize only the added, modified, or removed libraries and ask exactly: `O upstream alterou libraries. Deseja verificar se há atualizações nas demais libraries? a) Sim b) Não`. Do not load `eui-libs` or run the checker until the user chooses a). If the user chooses b), continue without claiming the other libraries are current; when needed, say only `Demais libraries: não verificadas`. In Both mode, an accepted check applies to Retail after Sync A and PTR after Sync B, with separate reports, lockfiles, approvals, and commits.

Report in a few Portuguese progress lines: preflight scope and clean/dirty state; release target, incoming release commit count, excluded post-release count, and only branches that changed; then the install checkpoint in local Windows. Surface errors, conflicts, feature risks, and required choices. Keep hashes other than the release summary, full status, fetch output, checkout output, temporary paths, copied-file lists, and line-ending details out of routine output. Report line-ending fix scope only if relevant.

## Final update report

Include the mandatory [Patch Notes release-date footer](../../references/patch-note-dates.md#required-update-footer)
and the Token Savings report on every outcome.

Before modifying either selected branch, record its initial commit. In Both
mode, capture both baselines before any branch mutation. Reuse the immutable
delivery bases when Cloud delivery applies. Report the initial and final
commits separately for each selected branch in Portuguese, including on a no-op.
Give each additional relevant commit a separate entry when reporting it.

Resolve each reported commit to its full object ID with
`git rev-parse --verify "<ref>^{commit}"` and obtain its display SHA from Git.
Validate that `origin` points to `hellsy55/EllesmereUI` for fetch and push
before using the URL below. Confirm that the commit is reachable from the
corresponding published branch tip, using the verified origin fetch for
existing commits and remote confirmation after a push for newly published
commits. Check ancestry with `git merge-base --is-ancestor`; only exit 0
proves reachability. A local ref or an abbreviated SHA is insufficient evidence.

Format each verified published commit as
`[SHORT_SHA](https://github.com/hellsy55/EllesmereUI/commit/FULL_SHA)`.
For an unpublished commit, a failed push without independent publication
evidence, or unavailable verification, report the SHA as plain text with its
actual publication status. A no-op may link its existing published commit.
Keep GitHub links separate from artifact and Drive links and out of the
copy-ready English functional summary.

## Local installation policy

Installation policy changes remain centralized in `.tools/install/` and propagate from Retail to PTR through Sync B. Records remain independent per AddOns destination; branch sync never deletes installed folders. The install skill owns the shared transaction and fingerprint cleanup rules. Installation backups are temporary recovery data: remove only the current operation's backups after success or verified complete rollback, preserve incomplete recovery and preexisting backups, and report cleanup failures.
