# EllesmereUI snapshot and delivery provenance

The downloader and generated portable installers resolve an exact branch ref
in `hellsy55/EllesmereUI` over HTTPS. They load the TOC policy from that
revision and use that SHA for every archive transport. If the ref moves
during verification, retry the operation. A PTR policy must explicitly carry
the pending-target list. An empty list is valid after confirmation.

An explicit `ArchivePath` must match the SHA-256 of a fresh trusted download
of the pinned revision. A ZIP from a different transport can have different
bytes even if it contains the same tree. If the comparison fails, obtain a new
archive through the installer. The elevated process repeats the trusted
lookup and byte check, and checks the expected revision, digest and archive
path passed by its parent. On Windows, a read-sharing handle prevents writes
and deletion from verification through extraction. The policy extracted from
the download must also equal the policy retrieved independently.

The digest records continuity of the bytes obtained over HTTPS. It does not
create an independent signature from GitHub, and it does not defend a Windows
session whose scripts, process arguments or approved local trust store are
already under another user's control.

For a manually delivered protected EUI PTR ZIP, the proposed SendTo rollout
uses an independently approved delivery record containing repository, project,
file name, artifact kind, branch, Git base and ZIP SHA-256. Import approval
from an authorized delivery report into the local user's approval store. A
comment or sidecar supplied with an unverified ZIP cannot grant approval.
Internal file hashes validate payload integrity after approval. Protected
commit ZIPs continue to use their Git branch, ancestry and clean-tree checks
for authorized development. The approval store and import method require
review before operational activation.

Portable EllesmereUI exports publish a UTF-8 ZIP comment containing exactly
`eui_snapshot_export` (version 1), `repository`, `branch` and the full
`revision`. There are no metadata files inside the archive. The marker
selects snapshot verification. It carries no authority. The receiver resolves
the configured fork and target, verifies any historical revision against the
current branch and both policies, downloads the pinned tree, and rebuilds
the official payload. The receiver compares every file name, length and
SHA-256 while holding the received ZIP open for reading. A protected
delivery uses its separate manifest, approval and integrity checks, including
the policy-mapped TOC entries in that delivery. A failed route is terminal.

Stock exports require a fresh archive download during SendTo verification.
Export preparation and the elevated installer keep independent reference
downloads for byte continuity. Different ZIP transports can produce different
archive bytes. The source check fails closed when this occurs, or when the
network cannot provide the required pinned revision.

Keep the pending entry until the actual PTR build and Interface ID have been
confirmed. Then update the PTR Interface and affected TOCs, remove the entry
from the list, keep the list present, validate both targets and regenerate
the final portable bundles using the real policy. Fixture bundles use isolated
transport and policy overrides and must never be activated.
