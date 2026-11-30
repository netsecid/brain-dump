import AppKit
import SwiftUI

struct CaptureView: View {
    @ObservedObject private var store = Store.shared
    @State private var text = ""
    @State private var refreshTimer: Timer?
    @FocusState private var focused: Bool

    var onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 9) {
                Image(systemName: "lightbulb.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(.yellow)
                TextField("Dump an idea…", text: $text)
                    .textFieldStyle(.plain)
                    .font(.system(size: 15))
                    .focused($focused)
                    .onSubmit(submit)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 13)

            Divider()

            if store.recent.isEmpty {
                Text("Nothing captured yet.")
                    .font(.system(size: 12))
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
            } else {
                VStack(alignment: .leading, spacing: 7) {
                    ForEach(store.recent.prefix(4)) { entry in
                        HStack(spacing: 7) {
                            Circle()
                                .fill(.quaternary)
                                .frame(width: 5, height: 5)
                            Text(entry.text)
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.tail)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
            }

            Divider()

            HStack(spacing: 12) {
                Text(store.status)
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)

                Spacer()

                Button(action: chooseFolder) {
                    Image(systemName: "folder")
                        .font(.system(size: 12))
                }
                .buttonStyle(.plain)
                .help("Choose synced folder")

                Button(action: openInbox) {
                    Image(systemName: "doc.text")
                        .font(.system(size: 12))
                }
                .buttonStyle(.plain)
                .help("Open inbox.md")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
        }
        .frame(width: 400)
        .onAppear {
            store.reload()
            focused = true

            // The inbox can be edited outside the app (Obsidian, an editor, another
            // machine). Poll its mtime while the popover is open so ticks and new
            // items show up without waiting for a git sync.
            refreshTimer?.invalidate()
            refreshTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
                store.reloadIfChanged()
            }
        }
        .onDisappear {
            refreshTimer?.invalidate()
            refreshTimer = nil
        }
        .onExitCommand { onDismiss() }
    }

    private func submit() {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            onDismiss()
            return
        }
        store.capture(trimmed)
        store.syncInBackground(message: "capture: \(String(trimmed.prefix(40)))")
        text = ""
        focused = true
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Use folder"
        panel.message = "Pick the local clone of your synced idea repo"

        if panel.runModal() == .OK, let url = panel.url {
            store.config.repoPath = url.path
        }
    }

    private func openInbox() {
        NSWorkspace.shared.open(store.inboxURL)
    }
}
