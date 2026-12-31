# Commit summary checkpoint

Use a single concise English imperative subject covering all meaningful changes.
Use `Module (type): brief description` with a recognizable module and type,
such as `fix`, `feature`, `chore` or `docs`. Group descriptions of the same
module and type with `; `, keep different types for one module adjacent,
separate sections with `. ` and omit a final period. This applies to every new
fork commit, including syncs and library commits. Use the applicable module for
ordinary changes.

Begin Retail sync merge subjects with `EUI (chore): merge upstream release vX.Y.Z`.
Begin XPTR sync merge subjects with `EUI (chore): merge Retail release vX.Y.Z into PTR`
when introducing a release the destination does not already contain. Otherwise
use `EUI (chore): merge Retail changes into PTR`. Append
`; preserve fork customizations` only after verifying preservation. Add sections
for meaningful functional changes introduced during integration.

Release versions are allowed. Keep upstream PR and commit identifiers in the
review report. Use the configured user identity and the approved subject as
the entire message, without a body, attribution lines or trailers.

Before requesting approval, save the exact subject as UTF-8 in a temporary
message file and validate it with the frozen Python runtime:

```text
<python> -B .tools/commit_summary.py --message-file <message-file>
```

After approval, verify the existing staged checkpoint and run this check again
on the same file immediately before committing. Pass the approved message
file to Git without adding trailers. A changed subject requires renewed review.

Before publication, freeze the remote destination, candidate and official
upstream tips. Use the native Git executable:

```text
<python> -B .tools/commit_summary.py --git <absolute-git> --outgoing <remote-tip> <candidate> <upstream-tip>
```

The range is every commit reachable from the candidate except ancestors of
the previous destination or the official upstream tip. It checks fork merge
commits and leaves inherited and already published messages alone. Missing
history, an invalid subject or any body blocks publication. The push workflow
checks the same range on maintained branches. GitHub reports its result
after a push; the local check must pass before any authorized push.
