# Distribution and deletion checkpoints

Apply these gates locally and in Cloud on Retail and XPTR, including no-op
updates, origin fast-forwards, PR integrations and PR Sandbox Testing. Use the
frozen Python and absolute native Git. Mirrored main remains outside fork gates.

## Before integration

Freeze the previous destination, previous source, incoming source, and each
best merge base as described in the semantic audit. Run the baseline gate on
a clean copy of the destination identified by its full revision:

```text
<python> -B .tools/distribution_integrity.py --phase baseline --target <destination> --root <baseline>
<python> -B .tools/deletion_integrity.py audit --git <absolute-git> --base <previous-source> --destination <destination-sha> --incoming <incoming-sha>
```

Use the existing PowerShell discovery from the packaging audit. The
distribution gate prepares an empty temporary directory with the maintained
snapshot packager, then checks the exact filenames and active load graph in
that output. It never copies to a game directory. Reuse successful evidence
only for the same root contents, packager, policy, and target.

Baseline failures are pre-existing. Stop before integration and report them
separately; use the existing correction and approval path before proceeding.
In Sync B, also run the distribution gate on the exact frozen Retail source
with `--phase sync-b-source --target new-features` before advancing XPTR,
including when no merge is needed. The XPTR destination uses its own target.

## Reconcile removals

Use the report even when Git labels the change as a rename. It derives
removals from exact path inventories and lists identical new Git entries as
leads, including ambiguous copies. Use native rename-aware diffs and inspect
history for edited replacements, type changes and same-path API changes.
With several best bases, compare each wherever provenance changes the result.
For PRs, use the verified PR base and head representing the reviewed range.

For each affected path, trace surviving TOC and XML entries, packaging rules
and fork-only consumers under the existing semantic audit. Keep intentional
removals retired during Combine unless an approved fork dependency requires a
different outcome. Preserve fork features, migrating their consumers when the
resolution is clear and authorized. Escalate ambiguous or incompatible behavior
through the existing decision checkpoint. For an orphaned upstream reference,
prepare the smallest correction consistent with the proven removal or
replacement and include it in the ordinary review and approval.

## Candidate

Repeat the audit with `--candidate <tree>` using the exact reviewed tree or
`git write-tree` after staged conflict resolution. Reconcile every retained
source removal, candidate-only removal and lost fork-only path against the
approved outcome before accepting the candidate. Reuse the baseline result for
proven identical no-ops.

Run `distribution_integrity.py --phase candidate --target <destination>
--root <candidate>` after the existing manifest checkpoint, on an isolated
exact snapshot of the tree intended for commit, publication or packaging.
Pass the saved deletion audit JSON with `--removal-report` when incoming paths
were removed. The validator reports active load references to those paths even
when the candidate has retained them. Review every reported consumer and trace
historical mappings where the candidate moved or excluded an old path.
Resolve and review every diagnostic before continuing. Changes to the tree,
including manifest repairs, library changes and manual conflict resolutions,
invalidate previous evidence. Record separately which phase failed.

The graph checks suite TOCs, their per-file game-type restrictions, every
supported text locale, XML load chains and implicit root Bindings.xml. Embedded
TOCs do not start load graphs. Computed Lua loads and non-load assets require
the existing semantic and targeted runtime reviews. Blizzard Interface
resources outside AddOns are external to the suite.

## Archives

The release wrapper checks the graph in the actual packager ZIP before
publication. For incremental installer and commit archives, keep all existing
schema, path, base, hash and approval checks. Additionally run:

```text
<python> -B .tools/deletion_integrity.py zip --purpose <commit-or-installer> --target <destination> --before <baseline-snapshot> --after <candidate-snapshot> --archive <final-zip>
```

Use exact Git-blob snapshots for commit verification, with repository metadata
outside the snapshot, and the actual prepared AddOns directories for installer
verification. Use the consumer's required byte normalization for snapshot
routes. The delta check proves that explicit deletions and ZIP entries
reconstruct the candidate inventory and bytes. For complete snapshot routes,
compare the whole archive inventory and bytes with the prepared candidate and
independently verify the removal plan against the prepared baseline. Reject
unsupported or ambiguous operations through the existing protocol.

Run the existing TOC tests and `<python> -B .tools/tests/test_distribution_integrity.py`
when changing these gates. No ZIP delivery is needed for tooling-only changes.
