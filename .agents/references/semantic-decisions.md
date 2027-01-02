# Semantic integration decisions

Record durable human decisions here as they are made and reviewed through the
normal update workflow. Keep one current entry per feature and branch scope,
with a link to any superseded decision when it matters to interpreting history.

Each entry records the module and feature, destination/client scope, the
approved behavior and intentional exclusions, affected symbols or configuration
keys, the settings/data compatibility contract, and evidence identifying the
previous and new source or the applicable decision. Include the decision date,
the approving maintainer or decision reference, and the material assumptions
that would require a new choice. Retain enough history to recognize an
intentional removal even when the old code has disappeared. Do not turn this
record into an inventory of unchanged features or list speculative findings.

For an approved removal, record the behavior or dependency identity, known
former names, paths and load points, and any approved successor or retained
compatibility data. For a vendored dependency, include its external key and
source, tracked roots, packaged locations, and the approved disposition of
the declaration, tracked payload, distribution and loading. Describe how to
recognize reintroduction under a new name, path or loader. At each relevant
audit, compare the incoming and candidate behavior or inventory with that
contract, including previously excluded contents that a packaging change makes
distributable again. Reopen the decision if material premises change.

## Decisions

### 2026-12-13 - Retire legacy oUF from Unit Frames

- Decision: Approved by the fork maintainer for Retail and its later XPTR
  integration. Keep the upstream Unit Frames engine and retire the legacy oUF
  dependency and its tracked and distributed payload.
- Evidence and identity: Upstream Release v8.8.3
  (`8f60308068172c6ca171c8043d8e063ffe4c95ee`) removed the
  `EllesmereUIUnitFrames/Libs/oUF` external from
  `https://github.com/oUF-wow/oUF` (tag `13.4.5`), the
  `Libs/oUF/oUF.xml` TOC load, and the `X-oUF` identity. Its approved
  successor is `EUI_UnitFrames_Engine.lua`. The tracked root and its packaged
  location are both `EllesmereUIUnitFrames/Libs/oUF`.
- Compatibility and recurrence: Preserve the Unit Frames engine and its
  existing fork behavior and settings. Check for the legacy dependency by
  source, payload, TOC/XML loads, registration, and distribution even if it
  returns under another path. Reopen if a future engine or client actually
  requires oUF again.
- Delivery status at approval: The upstream loader replacement is already
  present. Removal of the fork's tracked payload is pending as a separate
  addon change and has not been published by this policy.

### 2026-12-13 - Retire the fork's Currency Count

- Decision: Approved by the fork maintainer for Retail and its later XPTR
  integration. Remove the fork's Currency Count control, tooltip behavior, and
  feature-specific tracking. Preserve historical saved data without clearing
  or repurposing it, and preserve Offline Bags integration with Syndicator.
- Evidence and recurrence: The EUI v10.1.3 audit found a Currency Count caller
  targeting a missing Bags function. Check the old Tooltips control and Bags
  tracking/callback paths, including `EllesmereUIBags_Offline.lua`, and trace
  actual tooltip consumers even if the feature returns under another label.
  Reopen if a proposed replacement changes storage or the Syndicator contract.
- Delivery status at approval: Pending a separate addon change. Historical
  data retention and the Syndicator integration must be verified on that
  candidate before approval for commit. No implementation or publication is
  recorded here.

### 2026-12-13 - Consolidate v10.1.3 audit duplicates

- Decision: Approved by the fork maintainer for Retail and its later XPTR
  integration. Consolidate confirmed duplicates while preserving approved fork
  behavior and persisted settings. Keep distinct controls where contexts or
  effects differ.
- Scope: Font Size Scale and Enable Blizzard Pause Menu; Character Sheet
  Mythic+ Rating and Item Level; Nameplates Enemy Buff Filter and Dispellable
  By Me; Raid Frames Show Group Numbers; Unit Frames Max Health Style, Max
  Health Opacity and related controls; Resource Bars Border Around All.
  Check exact settings paths, getters, setters and runtime consumers in the
  actual addon candidate. Preserve fork capabilities such as Character Sheet
  rarity coloring and Unit Frames synchronization and preview where they
  apply. Reopen if equivalence, persistence, client scope, or those guarantees
  change.
- Delivery status at approval: Pending separate candidate verification and
  commit. Verify coverage and intended behavior against the EUI v10.1.3 audit.
  The approval does not establish coverage of the ZIP or authorize unrelated
  changes in it. No implementation or publication is recorded here.

### 2026-12-16 - Consolidate status icons and retain independent Summon layout

- The maintainer approved this combination for Retail and XPTR during the
  v10.1.7 update (d83ea70d7 to 99641b4b7, Retail base aee281edd).
  Use one Status Icon checklist for the five existing flags, including
  showSummonPending. Keep showInOtherPhase off by default. Preserve saved
  choices and the separate summonPosition, summonSize and summonOffsetX/Y
  controls. Revisit if the runtime stops supporting independent placement.
- Keep the upstream Patch Notes version list for this release, dropping
  10.0.4 through 10.0.6 while retaining dates for the remaining entries.

### 2026-12-16 - Combine v10.1.8 raid layouts and reintroduce Level Up Toast as opt-in

- The maintainer approved the combination for Retail and its later XPTR
  integration of upstream release 7c45bb5b266725d48e11d1a5c6b10d3880ebd54f.
- Keep the 35-player raid layout, individual layout settings and saved
  thresholds. At upper sizes, choose the largest configured layout whose
  threshold has been reached. Defaults remain 21, 26, 31 and 36 for the 25,
  30, 35 and 40-player layouts respectively.
- Load the Level Up Toast on both clients and enable it only when
  `EllesmereUIDB.levelUpToast` is explicitly true. Retain explicit opt-outs;
  an absent value reads as off and resetting the option restores that default.
- Retain the historical v10.0.7 What's New entry and its established date.

### 2026-12-17 - Integrate v10.2 Bags, Raid Frames and Simple Loot Council

- The fork maintainer approved these outcomes for Retail and the subsequent XPTR
  integration of upstream release f3f47482864a72795f54973420c982f07a425f59.
- Adopt the Bags customization panel and conditional class tools. Preserve saved
  layout, header order, collapsible categories, the optionally hidden recent-item
  duplicates, and the Syndicator-backed offline view. Keep the WoW Forever low
  reagent warning independent of the Retail reagent-slot badge. Keep the
  disabled-category setting in live and offline reagent classification.
- Use one Cast By selector for buff indicators. Honor saved ownOnly values,
  support othersOnly, and preserve independent wrap direction and display above
  ready checks and markers.
- Distribute Simple Loot Council as a sibling addon while retaining separate
  standard and Camelot TOCs and the target-specific Interface policy.

### 2026-12-19 - Integrate v10.2.1 Bags, aura controls and Patch Notes

- Approved by the fork maintainer for Retail and subsequent XPTR integration
  of upstream release a2225d6477a45cd9052b941bf515500886978db0.
- Use the upstream Bags page for the reagent badge, gold tracking and Forever
  class tools. Keep saved badge size and X/Y offsets, separate reagent counts,
  the optional recent-item suppression and the Syndicator offline view.
- Keep the Raid Frames Cast By modes, independent wrap and marker placement,
  and the 35-player layout alongside upstream rank, self-visibility and icon
  scale options. Use the upstream Unit Frames aura stacking anchors for both
  orders and keep the fork's debuff clipping aligned with the same anchor.
- Use the upstream Patch Notes version list with the official v10.2.1 date and
  retained dates for surviving versions. Retire v10.0.9, v10.0.8 and v10.0.7
  from the displayed history. This supersedes the earlier v10.0.7 retention.

### 2026-12-21 - Integrate v10.2.3 Patch Notes history

- The fork maintainer approved combining the Retail Patch Notes changes from
  upstream release c31cfb9c0ef6f61a4b99bcc5a0878ab799f6d37a for the update covering
  Retail and subsequent XPTR integration.
- Keep the incoming version order and Premade Search link corrections. Apply
  the official v10.2.3 date and preserve established dates and applicable fork
  entries on retained versions. Retire the displayed v10.1.1 block and its
  exclusive content. This decision affects Patch Notes history only.

### 2026-12-21 - Preserve XPTR health text while integrating v10.2.3

- The fork maintainer approved combining XPTR 15b6317c30dd50d5553f33035a54db59e2a940ec
  with Retail 92207299ec16e4d8d4a3a599754192593680b3fc.
- Apply the shared-font duplicate rule, notice and undo in Nameplates. Preserve
  per-slot fonts for Custom and Effective Health and use the same ownership
  rule in the preview.
- Keep the XPTR Unit Frames percentage configuration, public-value probes
  and fallback when the client rejects abbreviation. Preserve the existing
  trailing-zero setting and normal and boss precision.

### 2026-12-26 - Consolidate Flyout Direction and update v10.2.5 Patch Notes

- The fork maintainer approved these outcomes for Retail and its subsequent XPTR
  integration of release b5d8c1f8a8113047a1fefc6ec6bb006b2c5bcd60.
- Keep one Flyout Direction control in the Number of Rows cog. Accept existing
  uppercase fixed directions and lowercase values, preserving automatic direction
  and the fork's Auto-Compact behavior.
- Keep the incoming Patch Notes version order, apply the official v10.2.5 date
  of 26/12/2026, preserve dates and applicable fork entries for retained
  versions, and retire the displayed v10.1.2 block and its exclusive entries.
  This retirement applies to the displayed history.

### 2026-12-26 - Keep independent Boss absorb styling in v10.2.5

- The fork maintainer selected independent Boss absorb styling for Retail and
  its subsequent XPTR integration of release b5d8c1f8a8113047a1fefc6ec6bb006b2c5bcd60.
- Keep Boss style and placement settings for live frames and the Boss preview.
  Use the upstream visibility key, with nil meaning enabled. The switch affects
  shield and heal absorbs and leaves Max Health styling independent.

### 2026-12-26 - Keep the configured bank view on every normal open

- The fork maintainer selected the saved Default Bank Type for each normal bank
  opening in Retail and the later XPTR integration of release
  b5d8c1f8a8113047a1fefc6ec6bb006b2c5bcd60.
- Open the Warbank for portable access. On the next normal opening, use the
  profile default and clear the old category selection.

### 2026-12-26 - Make shared Resource Bars backgrounds opt-in

- The fork maintainer approved keeping independent Health, Power, and Class
  Resource backgrounds by default in Retail and its subsequent XPTR integration
  of release b5d8c1f8a8113047a1fefc6ec6bb006b2c5bcd60.
- Turning off Choose background per bar explicitly copies Health's color,
  opacity, and gradient to Power and Class Resource. Shared mode exposes one
  editor on Bar Display. Existing profiles without this setting retain their
  independent values.

### 2026-12-28 - Align XPTR Patch Notes with v10.2.6

- The fork maintainer approved adopting the published v10.2.6 Patch Notes
  history when advancing XPTR to 7ce2feec8f5853ddf0d5aeae43d9eaa0545b696a.
  Retain the published order and dates of surviving versions, including
  28/12/2026 for v10.2.6. Drop the displayed v10.1.3 block and its exclusive
  notes, including the XPTR debuff timer and raid marker notes.
- The decision applies to the displayed history. It does not remove the
  associated addon behavior. Do not restore the block from an older XPTR
  tree during a later integration.

### 2026-12-29 - Combine v10.2.7 bag sizing and Patch Notes

- For the Retail integration of upstream release 05dc19f5e1457582ab854223c090fdb7f5b5f2a6,
  retain the fork's Auto-Expand Height preference, fixed bottom-right growth,
  base height and available screen limits. Keep Fit Items Only under Auto-Size
  to Fit, where it limits the category list's contribution to the window height.
  Keep bag-specific settings out of bank layout and size offline bags from
  the visible offline item panel.
- Keep upstream Patch Notes ordering, add v10.2.7 with the official date
  28/12/2026 and preserve existing dates and fork entries for retained releases.
  Retire the displayed v10.1.4 block and its exclusive content.

### 2026-12-30 - Adopt upstream Blizzard Skins in v10.2.8

- The fork maintainer selected the upstream Blizzard Skins implementation for
  Retail integration of release 289fe6841d5be41c9dab7200aa82f92d907d7e96.
  Use its options, runtime and shareable settings together. Combine other
  modules and retain compatible fork behavior.
- Use the upstream Patch Notes version order, apply the official v10.2.8 date
  30/12/2026 and preserve dates and fork entries for retained releases. Retire
  the displayed v10.1.6 block and its exclusive content in Retail and XPTR.

### 2026-12-30 - Restore the aura caster tooltip toggle

- Restore Show Aura Caster Name on Tooltip alongside Text Size Scale in the
  upstream Blizzard Skins options adopted in v10.2.8. Use the existing
  account-wide tooltipShowAuraCasterNames CVar and disable the control when
  the client does not expose it. This is a scoped exception to the preceding
  Blizzard Skins decision and applies to Retail and subsequent XPTR integration.

### 2026-12-30 - Integrate the final Compare & Import behavior

- The fork maintainer approved combining the remaining PR #4171 changes
  (`4605127` through `63dc0ed4d`) with the fork's Retail implementation and
  subsequent XPTR Sync B.
- Keep Sync membership intact. Block imports that may write values copied
  to another profile. In a synced module, only explicitly identified writes
  to independent settings and safe override additions or updates are
  eligible. Override removals can change Sync ownership and are blocked
  in this context. A row can still show a comparison when import is blocked.
- Keep the Class Resource spacing swatch always available. Import and
  undo treat its saved color and custom/default state as one change.
- Compare the World Refresh Timer and fixed Tooltip with read-only position
  providers. Legacy tooltip migration stays in live initialization. Unlock
  Mode comparison does not grant layout import. Default anchors that depend
  on another live frame, such as unsaved Self Combat Text attached to the
  player frame, may lack a comparable rectangle.
- Existing Compare exclusions still apply, including Appearance, account
  settings and character-specific data. Keep the feature-specific readers
  and setters for dynamic lists and managers.

### 2026-12-31 - Combine Compare & Import with the fork's sync protection

- Decision: Approved by the fork maintainer for Retail and XPTR. Incorporate
  upstream Compare & Import corrections while blocking individual, bulk and
  spell imports that would write through to other synchronized profiles.
  Keep the current sync memberships and saved settings.
- Related controls: Use one Max Buffs slider with the existing `maxBuffs`
  override key. Move Go Back to Last Unassigned Profile to General > Profiles
  & Backups, using the existing `EllesmereUIDB.unassignedSpecRule` values.
- Patch notes: Retire the v10.1.7 block, including its fork-supplied date,
  following the removal in upstream v10.2.9. Preserve the addon's behavior
  independently of this history change.
- Evidence: Upstream release `c31cf318635c744126bbd2de12b2eee1103543ab`
  and Retail publication `57dd3ddda9901abedba3d55b629f8287e7e090fa`.

### 2026-12-31 - Use official translations for shared locale keys

- Decision: For Retail and its Sync B integration into XPTR, reconcile locale
  updates and Combine resolutions against the frozen official upstream release.
  Preserve that release's wording and translations for every shared key,
  including GameNames and Simple Loot Council. Reconcile official additions
  and removals without reviving superseded translations or filling upstream
  omissions with stale fork copies.
- Fork compatibility: Retain fork-exclusive translations only when the final
  fork code still uses those keys, including verified dynamic consumers.
  Preserve client-specific manifest and load rules, Unicode, placeholders and
  formatting. Regenerate the tracked locale key catalog from the final
  integrated code and validate it on each destination.
- Evidence: Approved localization policy for Retail and XPTR, initially
  reconciled against upstream Release v10.2.9
  (`c31cf318635c744126bbd2de12b2eee1103543ab`).

### 2027-01-02 - Combine the Retail v10.3 integration

- The fork maintainer selected Combine for Retail v10.3. Use the upstream
  Weakened Soul renderer and migrate the saved enable flag to `weakenedSoul`
  only when that key is absent. Preserve explicit false values and saved RGBA.
- Combine the Immune Marks repaint and secret-value handling with the existing
  configuration. Preserve per-character HoverCast choices, synchronized profile
  write protection, and the Spell History GCD swipe, edge, interrupted-cast tint,
  freeze behavior, and channel identity.
- Keep the upstream Patch Notes order, apply the official v10.3 date
  02/01/2027, and retire the displayed v10.1.8 block while retaining the
  associated addon behavior and dates on surviving versions.
