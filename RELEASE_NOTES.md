# [0.1.1] - 2026-12-04

**RECOMMENDED** I highly recommend running /abfl rewrite with this update. It should not clear your past events but will rewrite the events in the following ways. You only need to do this once.
- Change event titles to show that it is a Fishing Log event with searchable keywords in Autobiographer
- Change the way the story is weaved or written in autobiographer

**The events should not go away but instead will just be rewritten to be a little cleaner. I recommend making a backup of your Saved Variables just in case though. I tested this on my playthrough and it did not erase any events**

## Added
- `/abfl purge` and `/abfl purge confirm` to cleanly remove synced Fishing Log entries from AutoBiographer without touching native or user-created events.
- `/abfl preview` to print sample woven fishing tales directly to chat.
- Settings panel in WoW's Options -> AddOns menu.
- Quiet Login toggle to silence routine startup and sync chat messages while keeping error and hook warnings visible.
- "Fishing Log" header label in the Event Journal detail pane for synced fishing entries, leaving other custom events unchanged.

## Changed
- Made `AutoBiographer_StoryWeaver` an optional dependency so Fishing Log events still sync into AutoBiographer without StoryWeaver installed.
- Combined simultaneous milestones from the same catch (such as Personal Best, Spot Record and Season Record) into a single journal entry.
- Switched Event Journal and recorded memory descriptions to concise stat labels using minutes/hours and omitting zero specimen counts, while keeping StoryWeaver's generated stories unchanged.
- Updated `/abfl rewrite` to update existing synced labels in place without changing their IDs, timestamps or generated stories.
- Updated `.toc` version metadata to `@project-version@` for CurseForge packaging.

## Fixed
- Guarded empty SavedVariables lookups so fresh characters with no Fishing Log or AutoBiographer history do not throw nil errors on login or slash commands.