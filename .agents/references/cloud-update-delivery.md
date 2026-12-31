# Cloud update delivery

While a PTR target is listed in `pending_interface_targets` in `.tools/toc_policy.json`, withhold its installer and commit ZIPs. Use disposable staging only for validation.

Load this reference for a normal EUI update in confirmed Codex Cloud. Read it
and [incremental ZIP delivery](incremental-zip-delivery.md) before the first
modification of any installable target to capture its initial state. For normal
Cloud updates, the incremental delivery reference supplies only the shared
installer naming, Retail v1 manifest, and shared safety and validation contracts. Its incremental ZIP
and v2 commit ZIP rules apply to Local delivery and other workflows that
explicitly require them. This delivery layer preserves
[AGENTS.md](../../AGENTS.md) and the [update skill](../skills/eui-update/SKILL.md).
Checkpoints, conflicts, approvals, merge semantics, libraries, and publication
remain governed by the normal project workflow. Use the frozen `cloud`
environment from the shared maintenance context. The physical installation
checkpoint is intentionally skipped in all modes. Continue directly to this
delivery and the final report after the required validation and publication.
Do not load physical installation instructions, show a menu, ask for local WoW
destinations, or run physical installation or line-ending fixes.
If that workflow fails or pauses for approval or a decision, the update remains
pending; do not generate final artifacts early. Options that do not execute an
update do not automatically receive ZIPs or an update summary.

## Immutable delivery base

Before the first modification of installable state, identify the installable
branch/state according to AGENTS.md and record its full SHA, short SHA, subject,
and addon version when safely determinable. Preserve this state as the immutable
delivery base. Auxiliary or mirror states may be recorded as needed by the
workflow, but never replace the installable base.

For EUI, Retail is `new-features`; PTR is `12.2-PTR-features`. Compare each
selected branch's initial state with its final state. In Both mode, capture both
bases before any modification and validate each branch independently. Never mix
Retail and PTR in one ZIP.

## Complete installer ZIPs

Complete the [distribution integrity checkpoints](distribution-integrity.md)
on each exact final candidate before building an archive. Verify the full
packaged inventory and reproduce the distributed removal plan from both
independently prepared snapshots before delivery.

Deliver one complete installer ZIP for each selected branch with an eligible
distributed delta and a compatible verification route. Use
`EllesmereUI_<description>_installer.zip` for Retail and
`EllesmereUI_<description>_XPTR_installer.zip` for XPTR. Both includes only
Retail and XPTR. Normal Cloud updates produce no commit ZIPs. Git commits and
pushes follow the normal workflow.

Compare each immutable base and final branch state under the maintained
[snapshot packaging policy](../../.tools/install/README.md), with the
[TOC policy](toc-compatibility.md) for that branch. Net distributed additions,
byte changes and removals determine eligibility, runtime deletions and the
functional summary. Deletion-only changes qualify. Skip no-ops and changes
limited to operational files. Withhold delivery and report an invalid or empty
final distribution.

Package every file in the validated final distribution, including unchanged
runtime files, modules, assets and vendored libraries required for a clean
installation. Apply the literal `.pkgmeta` ignores, moves and distribution
exclusions. Keep addon folders as siblings directly under `Interface/AddOns`,
with archive paths relative to that directory. Validate manifests and their
file references, and preserve final file bytes. Exclude repository metadata,
tooling, backups and nested archives.

For Retail, store compact UTF-8 JSON in the native ZIP/EOCD comment using the
installer contract in the incremental delivery reference: `schema_version: 1`,
`repository: "EllesmereUI"`, an empty `deleted_files` array, and exact
base-to-final distributed removals in `installer_deleted_files` (empty when
none). Use only installer metadata and respect the 65,535-byte comment limit.

For XPTR with no distributed removals, use the published snapshot export route.
Build the complete payload from the independently verified published revision,
using `New-EuiPackage -ForInstall -PortableCopy` and then
`Convert-EuiPortableText` in PowerShell 7. Use a clean source snapshot pinned to
the verified published SHA and an empty, disjoint staging directory. The
portable file-copy backend uses the same source, exclusion, move, TOC and
prepared-folder rules as the Windows Robocopy backend. Refuse a failed or
unverified preparation. Record exactly `eui_snapshot_export: 1`,
`repository: "hellsy55/EllesmereUI"`, `branch: "12.2-PTR-features"` and
`revision` (full SHA) in the native UTF-8 ZIP comment. The candidate Apply
must independently reproduce the inventory and bytes from that published
snapshot. Compare final packaged bytes after the required normalization.

Snapshot locator 1 carries no authorized removals. Once the protected full
XPTR producer and consumer are explicitly adopted, use the [protected full
XPTR snapshot contract](incremental-zip-delivery.md#protected-full-xptr-snapshot)
for complete distributions with supported removals. Prepare the verified base
and final from native Git archives with system and global configuration
isolated, replace objects disabled and `core.autocrlf=false`. Preserve Git
attributes and the canonical package transforms. Use PowerShell 7 with
`New-EuiPackage -ForInstall -PortableCopy` and `Convert-EuiPortableText`.
Prove the exact distributed delta and final inventory, then reopen and
verify the ZIP. Use the homologated generic producer with exact published XPTR revisions.
Run `python3 -B .tools/install/build-protected-xptr.py --repo <checkout> --base <base-sha> --final <final-sha> --output <isolated-output>/EllesmereUI_<name>_XPTR_installer.zip` as one command with a single output path.
For compact terminal output, add `--report <unused-sibling.json>`. Preserve the
full report as producer evidence, including its final archive name, SHA-256,
inventory and removal hashes. Without this option the producer prints the full
evidence. The report does not replace archive readback or the consumer's
independent verification.

Withhold an artifact when the adopted producer, compatible Windows consumer,
branch identity, hashes or policy cannot be verified. Retain Retail delivery
and the existing protected incremental contract where applicable.

Retail can use native Git and Python 3 without PowerShell to generate its ZIP. The independent
[packaging integration gate](packaging-integration.md) and its audit requirements
still apply. Reopen each ZIP and verify CRC, exact inventory and SHA-256 against
the full final distribution, EOCD schema, exact removals, structural and TOC
compatibility, and Retail/PTR routing. Reject unsafe paths, links, case-folded
duplicates, file/parent collisions and overlaps with removals. Report static
contract checks separately from Windows applicator tests and mark unverified
applicator or destination checks inconclusive. Withhold any ZIP whose base,
distribution or archive contract cannot be verified.

## Update summary

For each branch with a delivered ZIP, write an English summary covering the
complete net functional diff from its initial base to its final state. Include
final runtime code, behavior, UI, content, data, functional configuration, and
compatibility changes. Include libraries only when their actually distributed
runtime content changed. Omit reverted intermediate changes, workflow details,
merges as a process, checkpoints, debugging, intermediate conflicts, and discarded
attempts.

Exclude AGENTS.md, agent tools, Codex/Cloud tooling, environment maintenance,
helper scripts, bootstrap, proxies, checkout preparation, operational docs,
tests, CI/CD, checkers, drift baselines, locks, and infrastructure metadata.
Filter by effective final changes, never by commit names or subjects; retain the
functional portion of mixed commits. The summary shown to the user must contain
only functional addon changes present in the final result.

Use `Module (type): item; item. Module2 (type): item`: group the same module/type
with `; `, separate different groups with `. `, and omit the final period. Be
concise without omitting relevant functional changes. Show each summary in one
copy-ready code block.

## Additional Google Drive delivery

Preserve normal Codex artifact delivery. The user grants standing authorization
for routine uploads of validated final EllesmereUI installer ZIPs exclusively to
the private `Codex Artifacts/EUI` folder (`1h6YGWoHsGcxPwTyoGrfSYQFeGaur8tvb`).
This covers Retail and XPTR installers from normal Cloud updates and from
Upstream Testing and PR Sandbox Testing where the existing Testing workflow
already provides for Drive delivery. Preserve each workflow's artifact
eligibility, validation, and delivery checkpoints. If no eligible final
installer is produced, skip Drive delivery.

Before each upload, use the official Google Drive plugin/connector to confirm
that the exact folder ID identifies `EUI`, verify that its parent is
`Codex Artifacts`, and verify that the folder is owned by the user's Drive
account and private. Check direct and inherited sharing permissions for access
by anyone other than the owner, including public, link, domain, group, or
individual access. If any required check fails or cannot be verified, skip
the upload and report the reason. Never change sharing or use another destination.

Once the destination is verified, automatically upload the exact validated local
installer through the official connector without an additional workflow approval
checkpoint. Honor all mandatory platform and connector approvals.
Do not introduce external tools, dependencies, manual OAuth, API keys, or secrets.

After every upload, use the returned file ID for a fresh connector metadata read
and verify its filename, existence, and parent folder against the destination
above. Compare its size with the local ZIP when the remote size is available.
An upload response alone is not success; report `Google Drive: OK` only after
successful readback and matching metadata.

Drive is an additional post-generation delivery channel, never a prerequisite
for merge, update, commit, or push. If the connector or write capability is
unavailable, or upload or readback fails, report the actual error or missing
capability separately from the completed main workflow. Never claim Drive
success or revert or invalidate a correctly completed update/commit because
Drive delivery failed. Continue delivering any remaining valid final ZIPs.

## Final delivery report

Use the [final update report rules](../skills/eui-update/SKILL.md#final-update-report)
for GitHub commit links and publication status. Report each selected branch
separately, including when no ZIP was produced. Report in Portuguese:

- Target; initial and final versions, when available.
- Initial and final subjects with their respective short SHAs. Link only
  verified published commits, including any additional commits shown.
- For each validated ZIP, give the actual artifact download link when
  available, filename, packaged file count, manifest deletion paths (or none),
  and the installer verification status. Confirm that it contains the complete
  final installable distribution. If a ZIP was skipped or withheld, report
  the reason.
- State that physical installation was skipped in Cloud.
- For each ZIP with attempted Drive delivery: filename, local size, local SHA-256
  (reuse an existing hash or calculate it when inexpensive), `Google Drive: OK`
  or the actual error/missing capability, and the file link/ID returned by the
  connector when available. Keep delivery status separate from the functional
  update summary and distinguish main-workflow completion from Drive failure.
