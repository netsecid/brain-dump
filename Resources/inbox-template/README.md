# Idea Inbox

Append-only capture file. Written by the IdeaBar menu bar app on macOS, Obsidian
on Android, and any editor on Windows.

Format: `- [ ] YYYY-MM-DD HH:MM · idea text`

- Mark `- [x]` to complete an item — it disappears from the Mac app list.
- `.gitattributes` sets `inbox.md merge=union` so concurrent appends merge
  cleanly instead of producing conflicts.
