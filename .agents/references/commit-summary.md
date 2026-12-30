# Commit summary checkpoint

Use a single concise English imperative subject in the format required by
AGENTS.md. Keep release versions in the subject where relevant. Put upstream
PR numbers, links and commit identifiers in the review report. Bodies and
trailers are prohibited.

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
