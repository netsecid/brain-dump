import AppKit
import Foundation

// MARK: - Config

struct Config: Codable {
    var repoPath: String
    var inboxFile: String
    var autoSync: Bool

    static var `default`: Config {
        Config(
            repoPath: NSHomeDirectory() + "/Documents/idea-inbox",
            inboxFile: "inbox.md",
            autoSync: true
        )
    }

    static var supportDir: URL {
        let base = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("IdeaBar", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base
    }

    static var fileURL: URL { supportDir.appendingPathComponent("config.json") }

    static func load() -> Config {
        guard let data = try? Data(contentsOf: fileURL),
              let cfg = try? JSONDecoder().decode(Config.self, from: data)
        else { return .default }
        return cfg
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) {
            try? data.write(to: Config.fileURL, options: .atomic)
        }
    }
}

// MARK: - Entry

struct Entry: Identifiable {
    let id = UUID()
    let text: String
}

// MARK: - Store

final class Store: ObservableObject {
    static let shared = Store()

    @Published private(set) var recent: [Entry] = []
    @Published private(set) var status: String = "ready"
    @Published var config: Config {
        didSet { config.save(); reload() }
    }

    private let queue = DispatchQueue(label: "com.ideabar.store", qos: .utility)
    private var timer: Timer?

    var inboxURL: URL {
        URL(fileURLWithPath: config.repoPath).appendingPathComponent(config.inboxFile)
    }

    private init() {
        config = Config.load()
        reload()
        startTimer()
        queue.async { [weak self] in
            guard let self, self.pull() else { return }
            DispatchQueue.main.async { self.reload() }
        }
    }

    // MARK: Capture

    func capture(_ text: String) {
        let stamp = Self.formatter.string(from: Date())
        let line = "- [ ] \(stamp) · \(text)\n"

        do {
            let dir = inboxURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

            if !FileManager.default.fileExists(atPath: inboxURL.path) {
                try "# Idea Inbox\n\n".write(to: inboxURL, atomically: true, encoding: .utf8)
            }

            let handle = try FileHandle(forWritingTo: inboxURL)
            defer { try? handle.close() }
            handle.seekToEndOfFile()
            handle.write(Data(line.utf8))
        } catch {
            setStatus("write failed")
            return
        }

        reload()
        setStatus("saved")
    }

    // MARK: Read

    private var lastModified: Date?

    func reload() {
        lastModified = modificationDate()

        guard let content = try? String(contentsOf: inboxURL, encoding: .utf8) else {
            recent = []
            return
        }

        let parsed: [Entry] = content
            .split(separator: "\n")
            .compactMap { raw -> Entry? in
                let line = String(raw).trimmingCharacters(in: .whitespaces)

                // "- [ ] open", "- [x] done", "- [X] done" are items; anything else is prose.
                let open = line.hasPrefix("- [ ] ")
                let done = line.hasPrefix("- [x] ") || line.hasPrefix("- [X] ")
                guard open || done else { return nil }
                guard open else { return nil } // completed items are hidden

                let body = String(line.dropFirst(6))
                let text = body.range(of: " · ").map { String(body[$0.upperBound...]) } ?? body
                return Entry(text: text)
            }

        recent = Array(parsed.reversed())
    }

    /// Reparse only when the file actually changed. Safe to poll.
    func reloadIfChanged() {
        guard modificationDate() != lastModified else { return }
        reload()
    }

    private func modificationDate() -> Date? {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: inboxURL.path) else {
            return nil
        }
        return attrs[.modificationDate] as? Date
    }

    // MARK: Git sync

    func syncInBackground(message: String) {
        guard config.autoSync else { return }
        queue.async { [weak self] in
            guard let self else { return }
            self.setStatus("syncing…")
            self.syncBlocking(message: message)
            DispatchQueue.main.async { self.reload() }
        }
    }

    /// Synchronous commit + push. Safe to call from a background queue or the CLI.
    func syncBlocking(message: String) {
        guard config.autoSync else { return }
        guard isRepo() else {
            setStatus("no git repo")
            return
        }

        git(["add", config.inboxFile])

        // gpg may be configured globally but unavailable; retry unsigned rather
        // than losing the capture.
        if git(["commit", "-q", "-m", message]) != 0 {
            git(["-c", "commit.gpgsign=false", "commit", "-q", "-m", message])
        }

        let pulled = pull()
        let pushed = push()
        setStatus(pushed ? "synced" : (pulled ? "saved locally" : "offline"))
    }

    @discardableResult
    private func pull() -> Bool {
        git(["pull", "--rebase", "--autostash", "-q"]) == 0
    }

    @discardableResult
    private func push() -> Bool {
        if git(["push", "-q"]) == 0 { return true }
        return git(["push", "-q", "-u", "origin", "HEAD"]) == 0
    }

    private func isRepo() -> Bool {
        FileManager.default.fileExists(
            atPath: URL(fileURLWithPath: config.repoPath).appendingPathComponent(".git").path
        )
    }

    @discardableResult
    private func git(_ args: [String]) -> Int32 {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/git")
        process.arguments = ["-C", config.repoPath] + args

        var env = ProcessInfo.processInfo.environment
        env["GIT_TERMINAL_PROMPT"] = "0"                                  // never hang on auth
        env["GIT_SSH_COMMAND"] = "ssh -o BatchMode=yes -o StrictHostKeyChecking=accept-new"
        process.environment = env

        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice

        do { try process.run() } catch { return -1 }
        process.waitUntilExit()
        return process.terminationStatus
    }

    // MARK: Housekeeping

    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { [weak self] _ in
            guard let self, self.config.autoSync else { return }
            self.queue.async {
                guard self.pull() else { return }
                DispatchQueue.main.async { self.reload() }
            }
        }
    }

    private func setStatus(_ value: String) {
        DispatchQueue.main.async { self.status = value }
    }

    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f
    }()
}
