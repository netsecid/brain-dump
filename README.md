# IdeaBar

A tiny menu-bar capture box for macOS. Press **⌥Space**, type, hit Enter. The
idea lands in a plain markdown file that syncs to your phone and other machines
via git.

```
⌥Space → "spike: notch overlay for capture" → Enter → done
```

No Dock icon. No database. No server. No Xcode needed.

Built for the moment an idea arrives while you're doing something else — before
it's big enough to deserve a ticket.

## Build & install

Needs macOS 13+ and Command Line Tools (`xcode-select --install`).

```bash
./build.sh
open dist/IdeaBar.app                    # try it
cp -R dist/IdeaBar.app /Applications/    # keep it
```

Launch at login: System Settings → General → Login Items → **+** → IdeaBar.

## Use it

1. Click the 💡 in the menu bar, or press **⌥Space** from anywhere.
2. Type an idea, press **Enter**. The box clears, ready for the next one.
3. **Esc**, or **Enter** on an empty box, closes it.

- **Folder icon** — choose the sync folder.
- **Doc icon** — open `inbox.md`.

## File format

```markdown
# Idea Inbox

- [ ] 2026-11-30 06:08 · spike: notch overlay for capture
- [ ] 2026-11-30 09:41 · try a weekly review ritual
```

Change `[ ]` to `[x]` and the item disappears from the menu bar list. It's plain
markdown, so it renders in Obsidian, GitHub, and VS Code.

## Sync

Sync is **git**, not a service. Any machine that can `git pull` can read and
write the inbox.

### Create the repo

Create a **private** repository named `idea-inbox` (no README), then:

```bash
./scripts/init-inbox-repo.sh              # makes ~/Documents/idea-inbox
cd ~/Documents/idea-inbox
git remote add origin git@github.com:<you>/idea-inbox.git
git push -u origin main
```

The script writes `.gitattributes` with one critical line:

```
inbox.md merge=union
```

Append-only file + union merge = two devices adding ideas never conflict. That's
what makes this work without a server.

### Android

[Obsidian](https://obsidian.md) plus the **obsidian-git** plugin:

1. Clone the repo as a vault.
2. Enable *auto pull on startup* and *auto commit & sync* (every 10 min).

No terminal needed after setup.

### Windows

[GitHub Desktop](https://desktop.github.com) — clone once, edit `inbox.md`, done.
Or edit the file on github.com; the Mac app picks it up within 5 minutes.

### Mac

Commits and pushes in the background on every capture. Pulls on launch and every
5 minutes.

## CLI

The binary doubles as a command:

```bash
BIN=/Applications/IdeaBar.app/Contents/MacOS/IdeaBar
$BIN --add "idea from the terminal"
$BIN --list          # prints open items, one per line
$BIN --path          # prints the inbox.md location
```

Useful alias:

```bash
alias idea='/Applications/IdeaBar.app/Contents/MacOS/IdeaBar --add'
```

## Before you push

Public repos are forever — a secret deleted in a later commit is still in the
history. Run this first:

```bash
./scripts/privacy-check.sh
```

It checks every commit (not just current files) for credential-shaped strings,
absolute home paths, unexpected authors, dangling objects, and suspicious file
names. Exit code `0` means clean. Add your own patterns as arguments:

```bash
./scripts/privacy-check.sh 'acme-corp|internal\.host'
```

## Troubleshooting

**Every commit fails with `cannot run gpg`** — `commit.gpgsign` is on but no gpg
is installed. IdeaBar retries unsigned, so capture never breaks, but other repos
will fail. Fix globally with SSH signing (no gnupg needed, and GitHub shows
*Verified*):

```bash
git config --global gpg.format ssh
git config --global user.signingkey ~/.ssh/<your-key>.pub
```

Or simply stop signing: `git config --global commit.gpgsign false`

**Hotkey doesn't fire** — ⌥Space is hardcoded; it may be taken by another app.
Change `kVK_Space` / `optionKey` in `Sources/HotKey.swift` and rebuild.

**Status says `no git repo`** — the chosen folder has no `.git`. Run
`./scripts/init-inbox-repo.sh`, or pick the right folder with the folder icon.

**Build fails with `xcrun: error`** — install Command Line Tools:
`xcode-select --install`

## Not built yet

- Jira / issue-tracker export: turn unchecked lines into issues, then tick them off.
- Notch overlay instead of the menu bar.
- Configurable hotkey.
- Tagging (`#jira`, `#someday`) and filtering.

## Layout

```
Sources/
  main.swift        entry point + CLI mode
  AppDelegate.swift menu bar item + popover
  CaptureView.swift the popover UI
  Store.swift       file append, parsing, git sync
  HotKey.swift      global ⌥Space
Resources/
  Info.plist
  inbox-template/   files for a new sync repo
scripts/
  init-inbox-repo.sh
  privacy-check.sh   pre-push scan of history + working tree
build.sh
```

## License

MIT — see [LICENSE](LICENSE).
