import AppKit

let arguments = CommandLine.arguments

// CLI mode — handy for shell scripts, Shortcuts, Stream Deck, etc.
//   IdeaBar --add "some idea text"
//   IdeaBar --path
if let index = arguments.firstIndex(of: "--add"), arguments.count > index + 1 {
    let text = arguments[(index + 1)...].joined(separator: " ")
    let store = Store.shared
    store.capture(text)
    store.syncBlocking(message: "capture: \(String(text.prefix(40)))")
    exit(0)
}

if arguments.contains("--path") {
    print(Store.shared.inboxURL.path)
    exit(0)
}

if arguments.contains("--list") {
    let store = Store.shared
    store.reload()
    for entry in store.recent { print(entry.text) }
    exit(0)
}

// Menu-bar-only app: no Dock icon, no main window.
let app = NSApplication.shared
app.setActivationPolicy(.accessory)

let delegate = AppDelegate()
app.delegate = delegate
app.run()
