# Patch-note history checkpoint

Before integration, compare the patch-note table in
`EllesmereUIOptions/EUI__General_Options.lua` in the frozen previous upstream
state, the new eligible upstream release, and the destination before Sync A.
For Sync B use the previous integrated Retail state, the approved incoming
Retail candidate, and the current XPTR state. Carry the Sync A decision and
its removed identities into Sync B. Never use post-release upstream commits.

Export the three complete sources into temporary files using native Git with
byte-preserving stdout. Run the frozen Python runtime with
`-B .tools/patch_notes_history.py <previous> <incoming> <fork>`. Inspect the
actual blocks and branch history when the helper reports changed blocks,
possible renames, fork-only versions, or unrecognized structure. The helper
reports version-level candidates. Review entry-level additions, corrections,
moves, and removals within changed versions against the three complete blocks.
Use identity and placement to distinguish rewrites and reorganization from
intentional removal. Preserve a moved entry at its new location.
After resolving a version-level ambiguity from the three sources, rerun
the report with `--confirmed-removal <version>` for a confirmed upstream
disappearance. This records the analysis and does not apply a decision.

At the existing semantic decision or merge conflict checkpoint, recommend
`c) Combine` whenever intentional upstream history removal is confirmed.
Present each affected version or entry, the reason it represents a removal,
and any exclusively associated fork supplements that will also be removed.
Present uncertain associations for explicit decisions at that same checkpoint.
Include a clean integration in this gate when it would change this history.
The Combine selection authorizes the removals already presented. Keep the
existing approval for materially different outcomes and for the commit.

Build the reviewed table from the incoming history in incoming order. Apply
upstream corrections and reapply relevant fork entries and dates to retained
history. Drop the approved removed entries and their exclusive supplements.
For fork-only historical versions, verify their relation to the upstream
cut and prior decisions. Do not restore an approved removed block from a
later merge base, an older destination, or a displaced copy. Preserve addon
functions independently of patch-note history.

After the choice, save only the reviewed Lua table in a temporary file.
Invoke the same helper with the same three sources and
`--combine-approved <table> --candidate <integrated-lua> --output <new-file>`.
Pass `--removed-version <version>` for each approved removed version and each
superseded destination version label, including fork-only versions. Review
and use the new file for the candidate. The helper refuses an existing output
or an output table with a different version list or order from the incoming
history. It preserves every byte outside that table. Verify approved
entry-level changes and contextual forks separately against the reviewed
decision.

Before staged review, compare the final table with the approved decision and
the incoming history. Verify that removed identities stay absent, preserved
customizations remain, and the resolution changed no unrelated Lua bytes.
Keep the official patch-note dates checkpoint and existing validations.
