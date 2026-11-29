import AppKit
import SwiftUI

/// Help › Manual Checks…: the standing list of checks that need a person, from `docs/manual-checks.md`
/// in the linked source folder. Ticking a box writes it straight back to the file.
@MainActor
enum ManualChecksWindow {
    private static var window: NSWindow?

    static func show(appName: String, link: ProjectFolderLink) {
        if let w = window {
            (w.contentViewController as? NSHostingController<ManualChecksView>)?.rootView.model.reload()
            w.makeKeyAndOrderFront(nil)
            NSApp.activate()
            return
        }
        let model = ManualChecksModel(appName: appName, link: link)
        let w = NSWindow(contentViewController: NSHostingController(rootView: ManualChecksView(model: model)))
        w.title = "\(appName) Manual Checks"
        w.styleMask = [.titled, .closable, .resizable, .miniaturizable]
        w.isReleasedWhenClosed = false
        w.setContentSize(NSSize(width: 560, height: 560))
        w.setFrameAutosaveName("BSSManualChecks")
        window = w
        model.reload()
        w.center()
        w.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }
}

@MainActor
final class ManualChecksModel: ObservableObject {
    let appName: String
    let link: ProjectFolderLink

    @Published var checks: ManualChecks?
    @Published var missing = false
    @Published var showDone = false
    @Published var newTitle = ""
    @Published var message = ""

    init(appName: String, link: ProjectFolderLink) {
        self.appName = appName
        self.link = link
    }

    var sections: [(name: String, checks: [ManualChecks.Check])] {
        guard let all = checks?.checks else { return [] }
        var order: [String] = []
        var bySection: [String: [ManualChecks.Check]] = [:]
        for c in all where showDone || !c.done {
            if bySection[c.section] == nil { order.append(c.section) }
            bySection[c.section, default: []].append(c)
        }
        return order.map { ($0, bySection[$0] ?? []) }
    }

    var counts: (open: Int, done: Int) {
        let all = checks?.checks ?? []
        return (all.filter { !$0.done }.count, all.filter(\.done).count)
    }

    func reload() {
        message = ""
        guard link.isLinked else { checks = nil; missing = false; return }
        do {
            let read = try link.withFolder { try ManualChecksFile.read(in: $0) }
            checks = read
            missing = read == nil
        } catch {
            message = "Couldn't read \(ManualChecks.relativePath): \(error.localizedDescription)"
        }
    }

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.message = "Choose \(appName)'s source folder. Manual checks are kept in its \(ManualChecks.relativePath)."
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try link.link(to: url)
            reload()
        } catch ProjectFolderLink.Failure.notAProjectFolder(let app) {
            message = "That folder has no \(app).xcodeproj or project.yml. Choose the app's source folder."
        } catch {
            message = "Not linked: \(error.localizedDescription)"
        }
    }

    func create() {
        write(ManualChecks(text: ManualChecks.template(appName: appName)))
    }

    func set(_ check: ManualChecks.Check, done: Bool) {
        // Re-read first so an edit made in another editor isn't overwritten with stale text.
        do {
            guard let fresh = try link.withFolder({ try ManualChecksFile.read(in: $0) }) else { return reload() }
            guard let match = fresh.checks.first(where: { $0.line == check.line && $0.title == check.title }),
                  let next = fresh.setting(line: match.line, done: done) else {
                checks = fresh
                message = "The file changed since it was opened. Reloaded; tick it again."
                return
            }
            write(next)
        } catch {
            message = "Not saved: \(error.localizedDescription)"
        }
    }

    func add() {
        let title = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        do {
            let fresh = try link.withFolder { try ManualChecksFile.read(in: $0) }
                ?? ManualChecks(text: ManualChecks.template(appName: appName))
            write(fresh.adding(title: title))
            newTitle = ""
        } catch {
            message = "Not saved: \(error.localizedDescription)"
        }
    }

    /// Moves every ticked check outside Done to the end of Done. Re-reads first, like `set`.
    func moveTicked() {
        do {
            guard let fresh = try link.withFolder({ try ManualChecksFile.read(in: $0) }) else { return reload() }
            write(fresh.movingTickedToDone())
        } catch {
            message = "Not saved: \(error.localizedDescription)"
        }
    }

    func openInEditor() {
        try? link.withFolder { NSWorkspace.shared.open(ManualChecksFile.url(in: $0)) }
    }

    private func write(_ next: ManualChecks) {
        do {
            try link.withFolder { try ManualChecksFile.write(next, in: $0) }
            checks = next
            missing = false
            message = ""
        } catch {
            message = "Not saved: \(error.localizedDescription)"
        }
    }
}

struct ManualChecksView: View {
    @ObservedObject var model: ManualChecksModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content
            if !model.message.isEmpty {
                Text(model.message).font(.callout).foregroundStyle(.red)
                    .padding(.horizontal, 16).padding(.vertical, 6)
            }
        }
        .frame(minWidth: 420, minHeight: 320)
    }

    @ViewBuilder private var content: some View {
        if !model.link.isLinked {
            empty("Manual checks live in the app's source folder, in \(ManualChecks.relativePath).",
                  button: "Choose Source Folder…", action: model.chooseFolder)
        } else if model.missing {
            empty("This project has no \(ManualChecks.relativePath) yet.",
                  button: "Create It", action: model.create)
        } else {
            list
        }
    }

    private func empty(_ text: String, button: String, action: @escaping () -> Void) -> some View {
        VStack(spacing: 12) {
            Spacer()
            Text(text).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Button(button, action: action)
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .padding(24)
    }

    private var list: some View {
        VStack(spacing: 0) {
            HStack {
                let c = model.counts
                Text("\(c.open) to do · \(c.done) done").font(.callout).foregroundStyle(.secondary)
                Spacer()
                Button("Move Ticked to Done") { model.moveTicked() }
                    .disabled((model.checks?.tickedOutsideDone ?? 0) == 0)
                Toggle("Show Done", isOn: $model.showDone).toggleStyle(.checkbox)
                Button("Reload") { model.reload() }
                Button("Open in Editor") { model.openInEditor() }
            }
            .padding(.horizontal, 16).padding(.vertical, 10)
            Divider()
            if model.sections.isEmpty {
                Text(model.counts.done > 0 ? "Everything is ticked." : "No checks yet. Add one below.")
                    .foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(model.sections, id: \.name) { section in
                        Section(section.name.isEmpty ? "Checks" : section.name) {
                            ForEach(section.checks) { check in
                                CheckRow(check: check) { model.set(check, done: $0) }
                            }
                        }
                    }
                }
                .listStyle(.inset)
            }
            Divider()
            HStack {
                TextField("New check", text: $model.newTitle)
                    .onSubmit { model.add() }
                    .accessibilityIdentifier("bss-checks-new")
                Button("Add") { model.add() }
                    .disabled(model.newTitle.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(12)
        }
    }
}

private struct CheckRow: View {
    let check: ManualChecks.Check
    let toggle: (Bool) -> Void
    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Toggle(isOn: Binding(get: { check.done }, set: toggle)) {
                    Text(check.title)
                        .strikethrough(check.done)
                        .foregroundStyle(check.done ? .secondary : .primary)
                }
                .toggleStyle(.checkbox)
                Spacer()
                if !check.details.isEmpty {
                    Button(expanded ? "Hide" : "Steps") { expanded.toggle() }
                        .buttonStyle(.link).font(.callout)
                }
            }
            if expanded {
                Text(check.details).font(.callout).foregroundStyle(.secondary)
                    .textSelection(.enabled).padding(.leading, 22)
            }
        }
        .padding(.vertical, 2)
    }
}
