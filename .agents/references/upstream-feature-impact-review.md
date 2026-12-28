# Upstream Feature Impact Review

This is the semantic audit for [eui-update](../skills/eui-update/SKILL.md) in
Local and Cloud. Audit every incoming integration into Retail or XPTR, including
origin fast-forwards, clean merges, and changes in disjoint files. Keep the
review scoped to changed behavior and affected dependencies. Report in Portuguese.

## Freeze the evidence

For each operation, record the destination branch and its full pre-operation
commit, the exact incoming commit, all actual best common ancestors from
`git merge-base --all`, the previous source state (latest demonstrably
incorporated source state), and the proposed and final candidate identities.
Reuse the compact sync and packaging evidence where it matches these inputs.
The previous source can equal the merge base. Establish it from shared ancestry,
source history and prior integrations, independently of the merge base. For an
origin fast-forward, the previous destination is also the previously received
state of that source if ancestry proves it. With several best common ancestors,
inspect the relevant differences from each and use Git's actual merge result
for the proposal. Missing history or unresolved provenance material to a
decision blocks that decision. Record immaterial uncertainties as limitations.

For Sync A the source is the frozen eligible upstream release. Check relevant
intermediate commits and releases through that SHA. For Sync B the source is the
full frozen Retail tip and the previous source is the demonstrably incorporated
Retail state. Reuse Sync A evidence only where it applies to the XPTR candidate.
Compare an origin fast-forward separately against its older local destination
before advancing it, even if the subsequent release/Retail sync is a no-op.
Never use mirrored main or excluded post-release commits as Retail inputs.

Inspect the merge base(s) to both tips to establish the inherited behavior and
independent changes. Inspect previous source to new source to trace replacements
and removals, and previous destination to candidate to verify actual gains,
losses and coexistence. Compare the candidate to the incoming tree where needed
to explain which implementation and configuration survived. Use native Git for
critical evidence. Identify candidate trees or reviewed index/worktree content
precisely, including intended changes outside the index; invalidate applicable
evidence when inputs or candidate content change.

## Stage A: audit before integration

Run the path inventory audit from [distribution integrity](distribution-integrity.md).
Use its removals independently of the rename-aware diff, and reconcile its
candidate findings in the final semantic checkpoint.

Start with rename-aware changed paths and targeted history. Trace changed
contracts by functional area across files, including callers, control builders,
configuration, manifests and packaging, even without path overlap. Inspect
frozen code, relevant fork history, and [official patch notes](https://ellesmereui.com/patch-notes)
or relevant PRs/releases where they can be mapped to the eligible range. Notes
are leads; code and focused execution establish behavior. Record unavailable
metadata and continue when Git evidence suffices.

For a fast-forward the exact incoming tree is the proposal. For a merge, use an
available read-only merge preview isolated from the live refs, index and
worktree, or compare the inputs and document what could not be established
until integration. Pause before mutating the affected branch when the inputs
already indicate a material decision, including a fast-forward that would
enact it. When a clean preview is unavailable, do not claim compatibility.
Preserve the textual conflict procedure and inspect the actual candidate
before approving any newly discovered semantic resolution.

Trace each relevant change through the following:

- Removed, renamed, moved, replaced or refactored APIs and features. Trace
  callers, aliases, hooks, events, timers, frames, overlays, initialization and
  teardown. Check when both implementations can execute and at what cost.
- Equivalent or partly equivalent local and incoming features. Trace the visible
  controls, getters, setters, profile/override resolution, target objects,
  canonical SavedVariables paths or CVars, and the runtime readers and effects.
  Check defaults, resets, imports, exports and existing saved data. Compare the
  effective context (page, frame, unit, spec, client, profile, and predicates).
  Identical labels or keys are leads. Verify simultaneous reachability and
  equivalent responsibility before declaring a duplicate. Distinguish
  deliberately shared settings and mutually exclusive control variants.
- Legacy helpers, libraries, modules, manifests and mixed old/new structures.
  Trace XML/TOC inclusion, dependency and library metadata, distribution,
  dynamic dispatch, callbacks and cross-module references before classifying
  code as unused. A name search alone cannot establish absence of consumers.
- Silent customization changes and reintroductions. Compare the behavior and
  persisted state against scoped prior decisions. Check client availability,
  disabled-state behavior, combat and protected frames, Secret Values, taint,
  hot paths and migration effects where the change can reach them.

Expand beyond affected modules only on concrete evidence. Escalate material
signals to Stage B. If the review has no material findings, record scope,
evidence and limits briefly; continue without a semantic choice.
For example, follow a removed Bags provider to its Currency Count caller even
when the caller has no diff.
For an options overlap, compare both registrations and exercise affected
conditions before deciding whether both controls serve the same purpose.

### Verify cross-file options dependencies

When an incoming change affects an options builder or a provider it uses,
trace the affected fields and helpers in both directions, including unchanged
consumers and providers. In Stage A, compare the upstream and fork bindings.
Record the consumer, provider, actual table behind each alias, expected value
or callable, and TOC/dependency load order for each affected client and mode.

Repeat this trace on the final candidate for each destination, even after a
clean integration. Verify that the provider populates the same table the
consumer reads and does so before the first read. Check module-disabled guards,
load-on-demand and search prebuilding where applicable. Follow builder
execution through the affected section so an early error cannot leave later
controls missing. When tracing cannot establish the binding or availability,
use a focused Lua 5.1 fixture that exercises the affected provider and builder
paths, asserts that the dependent controls are reached, and substitutes only
unrelated WoW APIs. Do not inject the field under review into the consumer
fixture. Apply the final checkpoint's blocking rules to unresolved material
failures.

For example, the v10.2.1 Bags merge read `BagsNS.BAG_REAGENT_BADGES` while the
fork's `EUI_Bags_Data.lua` published `EllesmereUI.BAG_REAGENT_BADGES`. Reading
`badges.order` aborted the Extras builder immediately after its section
header, despite the field name matching and the Lua syntax being valid.

### Reconcile vendored external dependencies

When an eligible change removes, replaces, moves, or changes an external in
`.pkgmeta`, reconcile that dependency before integration and again on the final
candidate. Reuse the [packaging integration report](packaging-integration.md)
and any applicable library classification. Inspect the previous source, incoming
source, previous destination, and candidate declarations for old and new paths,
source URLs, pins, and replacement identities. Use the existing Git inventory
and distribution rules to check the old and new locations for tracked payloads,
including unchanged files and copies found through identity or load references.
Follow TOC and XML inclusion, module references, load-on-demand and library
registrations. Check the projected distribution after ignores and folder moves,
and verify the actual archive inventory when a package is built.

Record separately whether the dependency is declared, tracked, distributed and
loaded. A removed declaration or loader can leave directly versioned files in
the delivered package. A moved or changed dependency can leave two copies, or
a vendored copy that differs from what the packager collects. For example,
upstream Release v8.8.3 (`8f60308068172c6ca171c8043d8e063ffe4c95ee`) removed the
oUF external and the Unit Frames TOC include. A fork that still tracks
`EllesmereUIUnitFrames/Libs/oUF` must check the files, their packaged paths and
any remaining consumers before deciding their disposition.

Open Stage B for a material unresolved discrepancy or a proposed functional
change. Present applicable options such as keeping a justified fork dependency,
migrating to the replacement, or retiring the old tracked and distributed
payload with its dependent metadata. Never remove files based only on the
external diff, or require the optional online library check to complete this
reconciliation. On Sync B reuse Retail evidence only where XPTR has the same
declarations, tracked content, loading and distribution.

## Stage B: classify and obtain a decision

Classify each relevant occurrence as a functional fork-only customization,
fully upstreamed customization, partly upstreamed customization, removed or
replaced upstream feature, confirmed functional duplicate, intentional
justified duplication, demonstrably unused legacy code, confirmed regression or
incompatibility, possible semantic conflict requiring investigation, or false
positive. Label the evidence as observed fact, conditional risk (with its
trigger), or hypothesis. Investigate material uncertainty before clearing it.

Use exactly one read-only `deep_reviewer` when independent review could change a
consequential recommendation under AGENTS.md. Wait for the result before
recommending a choice. Handle routine cases in the main chat.

Before a merge, fast-forward or corrective edit enacts a material functional
choice, present a numbered report for each affected feature. Include branch and
module; paths, symbols and settings; previous source, new source, current fork
and proposed behavior; what runs or appears if both survive; capabilities or
settings at risk; and runtime, UI, persistent data, compatibility and
performance effects. Cite exact eligible commits and source locations. Explain
the technically viable alternatives, trade-offs, recommendation and any
remaining validation. Offer applicable choices:

- A. Adopt the incoming implementation.
- B. Keep the fork implementation.
- C. Consolidate on the current incoming architecture and preserve named
  fork capabilities.
- D. Keep both with an explicit functional justification.
- E. Retire the obsolete behavior while preserving legacy data as needed.
- F. Defer or stop the affected integration.

Wait for an explicit choice covering the named outcome and destination unless
existing authorization unequivocally covers both and its premises still hold.
An update request, clean merge, or passing check grants no functional choice.
Retain the [textual conflict procedure](merge-conflicts.md) and its exact menu.
Reuse a textual choice only for the semantic outcomes it actually authorizes.
A semantic choice grants neither textual resolution nor commit approval.

## Record durable decisions

Use the [semantic decisions record](semantic-decisions.md) in the verified
checkout and consult applicable entries from the frozen destination and source
histories. Check applicable removals against incoming changes and the final
candidate independently of whether the original symbol, external key or path
appears in the diff. Record approved decisions with continuing relevance (intentional
removal, replacement, consolidation or justified coexistence), in the same
reviewed change where possible. Preserve user-selected capabilities and
persisted settings. Use current architecture when the approved outcome permits
it. Record the selected behavior and compatibility contract, not a list of
historical code. Reopen a decision when branch scope, observable behavior,
settings, persistence, dependencies, or other material assumptions change.
Missing records do not prove authorization; use verified history as evidence,
and ask when it does not establish a relevant decision.

## Final semantic checkpoint

After the integration, any approved resolutions and all applicable corrections,
verify that native `git ls-files -u` succeeds with no entries, then audit the
actual final candidate. Use the same
frozen inputs and compare the exact result against the old destination and every
approved outcome. Cover both conflict-free merges and fast-forwards. Verify
that controls and consumers agree, references resolve in supported contexts,
no unintended duplicate or obsolete implementation runs, approved capabilities
survive, intentional removals stay removed, persistent data is preserved as
approved, and the diff stays within authorized scope. Check relevant TOCs and
distributed dependencies alongside the runtime. Check changed behavior again
after layout, date, manifest, packaging or library changes that affect the
reviewed candidate, and after staging if it differs from the reviewed content.

Use existing layout/runtime fixtures, Lua 5.1, guardrails, locale-keys, TOC and
packaging checks as applicable. Prefer targeted execution of the actual affected
builders/callers against explicit states and record what the fixture substitutes.
Static label/key counts, grep-based missing-symbol checks and path presence
cannot determine reachability, runtime bindings, dynamic loads or equivalence.
A deterministic assertion can establish a failure within its covered contract;
heuristic signals require confirmation. Record validation limits by client and
runtime context. See the focused behavioral examples in
`.tools/tests/test_semantic_audit.py`; they do not certify an addon candidate.

If a new material finding appears, return to Stage B before making the
functional edit. Confirmed failures and unresolved material semantic conflicts
block staged review, commit approval, publication, dependent Sync B and
completion or delivery. For a fast-forward already advanced locally, preserve
the unpublished state and use the approved correction path or stop; do not
reset the branch automatically. For a true ancestry no-op with no candidate
changes, skip integration audits. If it needs a correction, review the scoped
effect against the unchanged destination and audit the corrected candidate
before approval. Report the outcome independently for each destination.

## Sharing the instructions

Maintain these instructions, the decision record and the update skill together
on the maintained fork branches. Publish on Retail and propagate through the
normal approved Sync B. Cloud must load them from a verified fork checkout
under the [Cloud preflight](cloud-task-preflight.md). Mirrored main and the
external Cloud Launcher are outside this workflow.
