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

A [protected incremental XPTR installer](../../.agents/references/incremental-zip-delivery.md#protected-incremental-xptr-installers)
uses schema v2 and is applied through `SendTo > 01-Instalar ZIP no WoW`.
The applicator checks the embedded manifest, payload hashes, protected
inventory, TOCs and branch against the applicable local Git base and policy.
The ZIP is the only required download. Internal file hashes establish
consistency with the manifest and provide no independent authentication of
origin. Protected commit ZIPs continue to use their Git branch, ancestry and
clean-tree checks for authorized development.

Portable EllesmereUI exports publish a UTF-8 ZIP comment containing exactly
`eui_snapshot_export` (version 1), `repository`, `branch` and the full
`revision`. There are no metadata files inside the archive. The marker
selects snapshot verification. It carries no authority. In SendTo, the
applicator uses the trusted local clone of `hellsy55/EllesmereUI` and its last
fetched reference for the target branch. It verifies the pinned revision and
the applicable policies, reconstructs and packages the published tree from
local Git, and compares the complete inventory, file lengths and SHA-256
hashes while holding the received ZIP open for reading. It checks the local
reference again before writing. A failed verification blocks installation.

Export preparation and the elevated portable installer retain independent
reference downloads for byte continuity. Different ZIP transports can
produce different archive bytes. This download-based check fails closed on
a digest mismatch or if the network cannot provide the required pinned
revision.

Keep the pending entry until the actual PTR build and Interface ID have been
confirmed. Then update the PTR Interface and affected TOCs, remove the entry
from the list, keep the list present, validate both targets and regenerate
the final portable bundles using the real policy. Fixture bundles use isolated
transport and policy overrides and must never be activated.
