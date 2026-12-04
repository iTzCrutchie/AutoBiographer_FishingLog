Brings your catches, records and sessions from The Fishing Log into AutoBiographer and StoryWeaver.

AutoBiographer Fishing Log is a companion addon for AutoBiographer and The Fishing Log on World of Warcraft Forever. AutoBiographer_StoryWeaver is optional: journal recording and sync work without it. This addon reads your Fishing Log history and live catches, writes the notable moments into your AutoBiographer journal and, when StoryWeaver is enabled, weaves them into campfire tales.

## Features

- Live and past fishing memories: imports your existing Fishing Log history on login and records new milestones as you fish, without duplicating entries.
- Fishing moments:
  - Spot records: taking the record for a lake, river or coast.
  - Personal bests: your heaviest catch of a species.
  - Rare specimens: trophy catches worth remembering.
  - New species: the first time you land a fish for your log.
  - Sessions: a summary when you wrap up a longer fishing trip.
  - Bounties and matches: completed bounties and head-to-head fishing events.
- Scannable journal entries: fishing stats use concise labels with durations in minutes or hours, while Campfire Tales and StoryWeaver keep their existing story prose and titles.
- Fishing Log detail headers: synced fishing events show "Fishing Log" in the Event Journal detail header; other custom events keep their normal header.
- Keeps your journal clean: routine catches stay off by default, and short throwaway sessions are skipped unless you land something notable.
- Turn off what you don't want: each kind of fishing event can be toggled on or off.
- Combined milestones: a catch that earns a personal best and spot/season records gets one journal entry, with every source ID retained for deduplication. Live catches collect their milestones over a short 0.2-second window; delayed records update the same event.
- Native options: find AutoBiographer: Fishing Log under Options -> AddOns. Filter and quiet-login controls stay in sync with slash settings.

## Getting started

1. Install AutoBiographer, The Fishing Log and this addon, optionally adding StoryWeaver, then restart the game and log in.
2. Your existing Fishing Log milestones sync automatically. Go fish to record new ones as they happen.
3. Open AutoBiographer's Event Journal or Campfire Tales to read and weave stories from your fishing trips.
4. Type `/abfl config` to choose which fishing events get recorded.

## Commands

- `/abfl` or `/abfl status`: shows the detected versions of all three addons, hook status and synced entry count.
- `/abfl sync`: manually imports any unsynced Fishing Log entries.
- `/abfl dryrun`: previews unsynced entries without changing SavedVariables.
- `/abfl rewrite`: updates stat labels and consolidates legacy entries for the same catch, retaining their source IDs. Use `/reload` if old descriptions are cached. Saved tales and drafts stay unchanged.
- `/abfl purge`: shows the current character's owned entry count and confirmation instruction. `/abfl purge confirm` removes only this bridge's events and clears its character sync map. Other events, saved tales and settings are untouched. Use `/reload` for cached memories; `/abfl sync` imports retained source history again. Normal login backfill also resumes next login.
- `/abfl preview`: prints up to three fishing tales to your own chat frame. Requires installed, enabled StoryWeaver and synced, enabled fishing memories; never sends chat to other players.
- `/abfl config`: opens the filter settings.
- `/abfl config quiet on` (or `off`): silence routine login messages; defaults off. Red warnings/errors always remain visible. Also available in Options -> AddOns.

**AI DISCLAIMER:** Yes I used Codex to help write the code but the idea and the design and implementation came from me. I fully test each addon in game to check for any bugs or game breaking code before releasing. Programming is a side hobby for me.
