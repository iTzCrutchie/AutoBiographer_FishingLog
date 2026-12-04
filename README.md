# AutoBiographer: Fishing Log

Standalone companion for WoW: Forever, Interface 16001. Version 0.1.1.
Requires AutoBiographer, AutoBiographer_StoryWeaver, and TheFishingLog.
All bridge code and fishing story wording are original. No upstream source
files, artwork, or narrative templates are copied or edited.

## Install

1. Place this folder at `Interface/AddOns/AutoBiographer_FishingLog/`.
2. Put your own **uncompressed, non-RLE 64x64 or 128x128** `icon.tga` and
   CurseForge `icon.png` in `Media/`. No binary icon placeholders are supplied.
   The TOC already references `Media\icon`; `.pkgmeta` excludes `Media/*.png`.
3. Fully restart the client and enable all four addons for your character.

TOC order is `Core/Init.lua`, `Core/Utils.lua`, `Modules/FishingLogHook.lua`,
`Modules/AutoBiographerHook.lua`, `Modules/StoryWeaverHook.lua`, `Core/Core.lua`.
No libraries or optional UI module are required.

## Commands and filters

| Command | Behavior |
| --- | --- |
| `/abfl` or `/abfl status` | Dependency versions, installed hooks, warnings, current character's synced count |
| `/abfl dryrun` | New-entry count by category and up to five previews; changes no SavedVariables |
| `/abfl sync` | Import retained, enabled, unsynced milestones |
| `/abfl rewrite` | Rewrite existing bridge-owned journal descriptions in place; repeat runs report zero |
| `/abfl config` | List filters and usage |
| `/abfl config records off` | Disable one filter; use `on` to enable |
| `/abfl config catches` | Toggle a filter |
| `/abfl config minseconds 120` | Minimum routine session duration in seconds |
| `/abfl config minfish 3` | Minimum routine session fish count |

Filters are account-wide and persisted in `AutoBiographer_FishingLogDB.filters`.

| Filter | Default | Data |
| --- | --- | --- |
| `records` | On | Own all-time/season spot records, with a crown when uniquely heaviest |
| `bests` | On | Personal bests at each water, saved specimen bests, live rare specimens |
| `species` | On | First fishing cards, including saved first-catch origin when known |
| `sessions` | On | Nonempty completed sessions and season send-offs |
| `competitions` | On | Completed matches, ended bounty scores, locally settled bounty results |
| `catches` | **Off** | Additional ordinary live fish catches; no native statistics are incremented |
| `stories` | On | Make imported entries available as FishingLog story arcs |

Sessions must meet **both** minimums unless they contain a specimen, personal
best, or spot record. A personal best can be established from retained personal
record timestamps within the session's elapsed interval at a matching water;
newly imported sessions retain that exception in their own metadata. Source data
cannot recover a personal best that was already overwritten before import.
Setting either minimum to zero removes that constraint. Existing trivial session
events remain in the journal but are excluded from fishing memories/story arcs.

The bridge backfills automatically shortly after login. Live events then sync
without polling. Filters suppress new journal writes and fishing story candidates;
they do not delete existing journal entries. Re-enable a filter and run sync to
recover retained source data. Disabling `stories` leaves journal sync active.

## What the local source actually retains

Inspected local versions: **AutoBiographer 5.1.5**, **StoryWeaver 0.3.0**,
**The Fishing Log 1.1.8**. These are guarded internal adapters, not a promise of
compatibility with arbitrary future versions. Missing functions and failed hooks
produce a red chat warning once per login; independent modules keep running.

### AutoBiographer

`Api.lua` wraps game APIs; it exposes no public add/read journal event or fishing
statistics extension API. `Controller.lua` supplies internal `AddEvent` and
`GetEvents`. `Classes/Event.lua` supplies `CustomEvent.New(timestamp, coordinates,
text)`, producing `Timestamp`, `Type`, `SubType`, `Coordinates`, and `Text`.
The type and subtype come from its existing Custom enums; the bridge registers
no new event enums. Coordinates, if available, use `MapId`, `X`, and `Y` as
fractions, never today's position for a historical catch. Zone and subzone are
additional descriptive fields, not required fields of a CustomEvent.

`Controller.CharacterData.Events` points at `AUTOBIOGRAPHER_EVENTS_CHAR`.
The bridge writes only through `AddEvent`, which also queues journal refresh.
`UI/EventsPanel.lua` renders/sorts custom events using their normal text and time.
Existing event array positions are preserved: historical imports append rather
than reorder prior memories, because editor and other references use event indexes.

`Fishing.lua` already tracks casts, successful catches, escapes, fishing time,
and fishing loot attribution through native statistics. First acquired items and
statistic milestones can also produce native journal events. The bridge does not
call fishing statistic, item acquisition, or milestone methods, or imitate those
event types. A fishing card is an explicitly labeled TFL collection milestone,
which may concern the same item as a native first-acquisition entry.
`CampfireSharing.lua` consumes StoryWeaver's ordinary woven offers; the bridge
does not hook or send chat through it.

### The Fishing Log

| Store | Relevant schema |
| --- | --- |
| `TheFishingLogChar.profile.journal[itemID]` | `c` count, `b` best pounds, `s` best specimen pounds, `z` zone mask; optional `firstCatch={at,key,name,map,x,y}` |
| `TheFishingLogChar.records[spotKey][itemID]` | `{weight,name,when,specimen}` personal best |
| `TheFishingLogChar.caughtIn[itemID][zone]` | `{c,b,s,spot}` geographic aggregates; inspected, not a dated event archive |
| `TheFishingLogChar.history[]` | `when`, `solo`, `zone/sub`, duration/count/total/biggest/biggestName/specimens, finds/value/spots/recordStats/outcomes; match rows instead have `spot/sub/mode/host/place/players/count/total`; season rows have `season/xp/records/kings` |
| `TheFishingLogChar.bounties[kind][period]` | Legacy personal numeric scores |
| `TheFishingLogChar.profile.bountyProgress[kind][period]` | Modern `score`, `top`, `topFish`, `species`, specimen state |
| `TheFishingLogChar.profile.bountyRewardResults[kind]` | Latest locally settled `{period,place,xp,score,at,standings,specimen}` |
| `TheFishingLogDB.spots[spotKey]` | Shared `fish[itemID]` and `season[itemID]` records `{h,w,t,s}`, plus `seasonID` |
| `TheFishingLogDB` geography | `spotNames[spotKey]`, `spotWhere[spotKey]={map,x,y}`, `fishNames[itemID]` |

`TheFishingLog` exports its private addon namespace. It has its own event bus,
`On(event, fn)` / `Fire(event, ...)`, with callbacks receiving `(MF, ...)`.
It does **not** use CallbackHandler for these fishing notifications despite
bundling that library. `TFL_CATCH` supplies `itemID/name/link/weight/specimen/junk/
test/spot/zone/at`. Profile listeners run before the companion's catch listener.
Test catches and junk are ignored. `CheckSpotRecord` can settle later after record
sync, so the secure post-hook captures that delayed change too.

`Storage.lua` backs up the same data; the bridge neither parses macros nor asks
upstream to restore, merge, or rewrite anything. `Journal.lua`, `Rework/Journal.lua`,
and `Rework/History.lua` render these stores; they do not contain an additional
freeform journal archive. `Recap.lua` compares retained snapshots; missing records
do not prove a loss. `HallOfFame.lua` derives standings from known spot records;
the bridge does not import other players' catches or claim an offline victory.
`Match.lua`, `Goals.lua`, `BountyFormats.lua`, and the supporting Profile, Conditions,
BountyRewards, and Season code establish the milestone and history schemas above.
Fishing equipment/secure casting code in `Fishing.lua` is not hooked.

### Limits of historical reconstruction

- The source keeps current bests and aggregates, not every dated catch or every
  previous crown. Backfill imports retained milestones, not an invented archive.
- Undated cards/bests use the first import time as their journal timestamp;
  their metadata retains the unknown source timestamp. Internal snapshot notes
  are never included in player-facing prose. Import time never changes their
  deduplication identity.
- Individual live catches and specimens predating installation cannot all be
  recovered. TFL's temporary session catch list has elapsed, not epoch, timestamps
  and is not a SavedVariables catch archive; the bridge does not fabricate dates.
- Ended bounty scores are summaries. Settled results are explicitly **local**;
  they are not certified server standings. Current changing scores do not flood
  the journal. Source pruning limits how much bounty history can be recovered.
- Realm records are filtered through `IsMe`. Equal heaviest weights are left as
  records without claiming an unambiguous crown. Seasonal/all-time records are
  distinct accomplishments and can both generate entries for one fish.
- Source facts remain snapshots at import. `/abfl rewrite` updates descriptions
  from those facts; it does not change dates, IDs, coordinates or source snapshots.
  A session tally that settles later remains available in TFL.

## Complete upstream touchpoint inventory

No `AutoBiographer_Api` functions are called. The bridge relies on these internal
functions and exported tables; all calls and hook installation use existence
checks and `pcall`, and every callback is protected by `pcall`:

| Dependency | Functions invoked / hook targets | Tables read or extended |
| --- | --- | --- |
| AutoBiographer | `CustomEvent.New`; `AutoBiographer_Controller:GetEvents()` and `:AddEvent(event)` | `CustomEvent`; `AutoBiographer_Controller.CharacterData.Events`; each event's bridge-owned `ABFL` provenance |
| AutoBiographer memories | Runtime wrapper of `CampfireTales.GetMemory(event, catalogs, databases)`; guarded optional `AutoBiographer_EventWindow:QueueRefresh()` after rewrite | Changes returned memory data only for bridge-owned events; source entry `EventIndex` remains assigned by native `GetMemories` |
| TheFishingLog | `TheFishingLog:On(event, callback)` for `TFL_CATCH`, `TFL_MATCH_FINISHED`, `TFL_LOGIN`; `:IsMe(holder)` | `TheFishingLog`; `TheFishingLogDB` and `TheFishingLogChar` paths above; namespace `inert` and `cdb.profile.bountyRewardResults` for readiness/change detection |
| TheFishingLog secure post-hooks | `CheckSpotRecord`, `StopSession`, `CheckBountyRewards` | Catch flags `test`, `recordAllTime`, `recordSeason`; reward result identity |
| StoryWeaver | `AutoBiographer_StoryWeaver.Weaver.Invalidate()`, `.Weaver.Weave(...)`, `.Settings()` | `ArcKinds`, `ArcLabels`, `ArcShortLabels`, `Arcs.Detectors`, `Grammar.Kinds`, `Weaver`, `Disabled`; native `Weaver` consumes the bridge's prepared grammar |

Game API touchpoints: `CreateFrame` and frame event registration/scripts,
`hooksecurefunc`, `UnitName("player")`, `GetRealmName`, `GetServerTime` (or `time`),
`C_Timer.After`, `C_AddOns.GetAddOnMetadata` (legacy metadata fallback),
`issecretvalue`, `DEFAULT_CHAT_FRAME:AddMessage` (or `print`), and the normal slash
command globals, and `InCombatLockdown` to defer the optional journal refresh in
combat. No map API, protected equipment/casting/UI calls, or combat
unit values are needed. Source values are copied only after secret/type checks.
The bridge creates no named frames or extra global namespace.

## Deduplication and journal volume

`AutoBiographer_FishingLogDB` version 1 holds `filters` and `characters` keyed by
length-prefixed realm and `UnitName("player")` (fallback `Unknown`). Each character
holds a `synced` ID set, a live `serial`, and a diagnostic count. Session minimums
are stored at `AutoBiographer_FishingLogDB.sessions.minSeconds/minFish`. IDs are canonical
length-prefixed tuples, not collision-prone numeric hashes:

- Cards: item ID. Personal bests: water, item, source timestamp, weight.
- Realm records: all-time/season scope, water, item, source timestamp, weight,
  and season ID when applicable.
- Undated journal/specimen bests: item and saved best weight.
- History: completion time, solo/season/match origin fields, plus occurrence
  number for identical rows. Summary fields are excluded because they can settle
  after Stop. This supports retained history in normal source append order;
  upstream replacing indistinguishable rows cannot establish a new identity.
- Bounties: kind and period, separately for ended scores and settled results.
- Live fish: catch signature plus a persisted monotonic serial; the same catch
  callback table is accepted once during a login. TFL supplies no universal catch
  UUID, so arbitrary third-party replay as new catch objects cannot be recognized.

Every imported event carries `ABFL={Version,ID,Category,Detail}`. Successful writes
mark the ledger. If upstream inserts then throws during refresh, the bridge checks
the retained event before retrying. A missing bridge ledger can be recovered from
event provenance during sync. Dry-run reads both stores without repairing or
writing either. Keeping the ledger after deleting journal entries deliberately
prevents those entries being reimported; there is no destructive reset command.

With routine catches off, only meaningful categories write. Repeated syncs,
reloads, and relogs do not duplicate retained entries. One catch may legitimately
earn a card, personal best, specimen best and realm records. Historical backfill
can therefore produce many **notable** entries; inspect category filters and
dry-run results when choosing additional imports. Catch-triggered scans restrict
the fish/water inspected; reward post-hooks scan only when result identity changes.

## StoryWeaver integration

`Index.lua` indexes custom events, but existing detectors in `Arcs.lua` select
specific native subtypes and do not tell custom fishing stories. The bridge adds
one runtime kind, **FishingLog**, with its own guarded detector and prepared
grammar; no existing kind or function is replaced. It does not call
`Grammar.Prepare`, which would rebuild every upstream grammar.

AutoBiographer's separate `CampfireTales.GetMemory` custom-event branch used to
assign **A recorded memory** and paste the custom text before StoryWeaver was
involved. The bridge now wraps that data-only function at runtime: fishing
memories receive six seeded, woven suggestions and varied titles. Every
non-fishing result is preserved. Secure post-hooks cannot change return values,
so this adapter uses a guarded wrapper rather than `hooksecurefunc`. Generated
memories are cached per event/prose/voice/settings; the native editor still owns
selection, confirmation, drafts, and Save.

Each enabled imported milestone supplies a source-backed arc, retaining the
original event/index for the editor. Fish, pounds, spot, crown/specimen status,
session highlights, or match/bounty results become a specific story beat. Each
event type has six fresh prose variations; Heroic/Wry/Silly endings and six
event-specific titles vary the telling. StoryWeaver's own `Weaver.Weave`, sources,
title/255-byte budget, voice selection, popup offers and editor consume the kind.
Long details stay in the journal/provenance; narrative details are shortened at
UTF-8 boundaries to fit the existing chat budget. Because backfill appends events,
this detector uses the milestone itself rather than inferring a new chronological
play-session arc from the order of historical imports.

Try `/storyweaver preview 10`, or select a fishing memory in AutoBiographer's
Campfire Tales editor and click **Weave a tale**. The normal campfire popup gains a
Fishing offer when enabled. `/storyweaver arc FishingLog off` disables the kind
using upstream settings. The bridge's `stories` toggle also disables candidates.
It neither sends messages nor automatically publishes tales.

## Upgrading existing entries

Install 0.1.1, log in, and run `/abfl rewrite`, followed by `/reload` if old
memories are cached. The command finds events carrying bridge provenance IDs
even if a sync ledger needs recovery, updates only their descriptions, and prints
the changed count. A second run should rewrite zero. It neither adds events nor
changes sync IDs, timestamps, coordinates or native/custom events from elsewhere.
Existing drafts and **saved tales are not rewritten**; choose the refreshed memory
or click Weave a tale to create a new telling from the improved facts.

## Validation

`Tests/run.py` uses `lupa.lua51`, an actual Lua 5.1 runtime. From the workspace:

```text
python AutoBiographer_FishingLog/Tests/run.py
```

Install `lupa` in your Python environment if needed. The tests also recognize a
workspace-local `.abfl-tools` installation. Tests compile all shipped Lua and load
the local AutoBiographer event constructor/controller plus the actual StoryWeaver
index, detectors, grammar and weaver, plus actual Campfire Tales memory and editor
functions. They exercise fixtures for source schemas, immutable dry-run,
deduplication, filters, live hooks, partial-write recovery, deterministic prose,
session thresholds/exceptions, varied 255-byte tales, and in-place rewrite.
Tests are excluded from release zips. Actual client event ordering, combat taint,
and UI behavior still require the following in-game checks.

## Manual in-game test checklist

1. Back up your normal WoW SavedVariables. Install the companion and your icon;
   **fully restart the client**. Enable Lua error reporting if desired.
2. Log in with all dependencies enabled. Confirm green module/load messages;
   check any red compatibility warning. Initial backfill runs shortly after login.
3. Run `/abfl status`: verify dependency versions and all hooks, including
   StoryWeaver, are active. Record the synced count.
4. Run `/abfl dryrun`. After automatic backfill it should normally report zero.
   To test a nonempty preview, disable one category, earn a new milestone, then
   re-enable it and dry-run before syncing. Confirm the preview creates no journal
   entries and does not change the synced count.
5. Run `/abfl sync` twice. Only the first may import; the second must report zero.
   `/reload`, then repeat status/dryrun/sync. Relog and check again.
6. Catch a normal fish live with `catches` off. Native fishing statistics should
   continue normally and ABFL should add nothing unless a card, best, specimen,
   or record was earned. Test commands marked `test` must not import.
7. Earn a first card, personal best, rare specimen, and spot record if possible.
   Confirm the expected entries, fish name, pounds, water and record status.
   Check again after delayed record sync; repeating sync must add no duplicates.
8. End a nonempty solo session with `/tfl stop`; finish a match; when available,
   allow a bounty result to settle. Check session highlights, placing and locally
   settled bounty wording. Empty sessions should not create journal clutter.
9. Open AutoBiographer's Events journal. Confirm custom entries render and sort,
   known coordinates work on the map, and no internal snapshot notes appear.
10. Run `/storyweaver preview 10`; use the Campfire Tales editor to weave from a
    selected fishing memory and reroll/change voice. Verify specific fish/weight/
    spot or result details, and confirm existing non-fishing stories still work.
11. Toggle `stories` off/on and check story candidates. Disable a category, earn
    another milestone, and confirm no new journal write until re-enabled/synced.
    Enable `catches` briefly to verify opt-in catches, then turn it off again.
12. Catch fish while combat is active if the realm permits it, finish a session,
    reload and relog. Confirm no secret-value/protected-action errors. Story
    sharing itself remains a normal player click in upstream's UI.
13. On upgrading, run `/abfl rewrite` twice: the second changed count should be
    zero. Reload, select a fishing memory in Campfire Tales, and verify its title
    and opening suggestions are fishing prose rather than A recorded memory.
14. With defaults, finish a 43-second/3-fish session with no milestone: it should
    not import. A short session with a specimen, personal best or spot record
    should import. Test `/abfl config minseconds 30` and `/abfl config minfish 2`,
    then restore `120` and `3` when finished.
