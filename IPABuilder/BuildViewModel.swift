import AppKit
import Foundation
import Observation

enum BuildState {
    case idle
    case running
    case success
    case failure
}

struct RecentProject: Codable, Identifiable, Hashable {
    var id: String { "\(scheme)|\(path)" }
    let scheme: String
    let path: String
}

struct HistoryEntry: Codable, Identifiable {
    var id = UUID()
    let scheme: String
    let path: String
    let outputFolder: String
    let date: Date
    let result: String
    let ipaPath: String?
}

struct RecentProjectsStore {
    private static let key = "IPABuilderRecentProjects"
    private static let limit = 10

    static func load() -> [RecentProject] {
        guard let data = UserDefaults.standard.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([RecentProject].self, from: data)) ?? []
    }

    static func add(scheme: String, path: String) {
        var items = load().filter { !($0.scheme == scheme && $0.path == path) }
        items.insert(RecentProject(scheme: scheme, path: path), at: 0)
        items = Array(items.prefix(limit))
        if let data = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}

struct HistoryStore {
    private static let key = "IPABuilderHistory"
    private static let limit = 50

    static func load() -> [HistoryEntry] {
        guard let data = UserDefaults.standard.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([HistoryEntry].self, from: data)) ?? []
    }

    static func add(_ entry: HistoryEntry) {
        var items = load()
        items.insert(entry, at: 0)
        items = Array(items.prefix(limit))
        if let data = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}

@MainActor
@Observable
final class BuildViewModel {
    static let shared = BuildViewModel()

    var schemeName = ""
    var projectPath = ""
    var outputFolder: String {
        didSet { UserDefaults.standard.set(outputFolder, forKey: Keys.outputFolder) }
    }

    var state: BuildState = .idle
    var status = ""

    var showWelcome: Bool

    var recentProjects: [RecentProject] = RecentProjectsStore.load()
    var history: [HistoryEntry] = HistoryStore.load()
    var selectedHistoryId: HistoryEntry.ID?

    private enum Keys {
        static let hasSeenWelcome = "IPABuilderHasSeenWelcome"
        static let outputFolder = "IPABuilderOutputFolder"
    }

    private init() {
        let defaults = UserDefaults.standard
        let desktop = (NSHomeDirectory() as NSString).appendingPathComponent("Desktop")
        self.outputFolder = defaults.string(forKey: Keys.outputFolder).flatMap { $0.isEmpty ? nil : $0 } ?? desktop
        self.showWelcome = !defaults.bool(forKey: Keys.hasSeenWelcome)
    }

    var isRunning: Bool { state == .running }
    var isFormValid: Bool {
        !schemeName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !projectPath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func browseForProject() {
        let panel = NSOpenPanel()
        panel.title = "Select Project Folder"
        panel.message = "Choose the folder that contains your iOS project (.xcodeproj)."
        panel.prompt = "Select"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = URL(fileURLWithPath: projectPath, isDirectory: true)

        if panel.runModal() == .OK, let url = panel.url {
            projectPath = url.path
        }
    }

    func browseForOutputFolder() {
        let panel = NSOpenPanel()
        panel.title = "Select Output Folder"
        panel.message = "Choose where the .ipa file will be saved."
        panel.prompt = "Select"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = URL(fileURLWithPath: outputFolder, isDirectory: true)

        if panel.runModal() == .OK, let url = panel.url {
            outputFolder = url.path
        }
    }

    func selectRecent(_ item: RecentProject) {
        schemeName = item.scheme
        projectPath = item.path
    }

    func loadHistory(id: HistoryEntry.ID) {
        guard let entry = history.first(where: { $0.id == id }) else { return }
        schemeName = entry.scheme
        projectPath = entry.path
        outputFolder = entry.outputFolder
    }

    func openHelp() {
        showWelcome = true
    }

    func dismissWelcome() {
        UserDefaults.standard.set(true, forKey: Keys.hasSeenWelcome)
        showWelcome = false
    }

    func build() {
        guard !isRunning else { return }
        let scheme = schemeName.trimmingCharacters(in: .whitespacesAndNewlines)
        let path = projectPath.trimmingCharacters(in: .whitespacesAndNewlines)
        let output = outputFolder.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !scheme.isEmpty, !path.isEmpty else { return }

        state = .running
        status = "Starting build…"

        Task {
            let outcome = await BuildRunner.run(scheme: scheme, projectPath: path, outputFolder: output)
            if outcome.succeeded {
                let ipaPath = outcome.message
                state = .success
                status = "Done. IPA created at: \(ipaPath)"
                RecentProjectsStore.add(scheme: scheme, path: path)
                recentProjects = RecentProjectsStore.load()
                HistoryStore.add(HistoryEntry(scheme: scheme, path: path, outputFolder: output, date: Date(), result: "success", ipaPath: ipaPath))
                history = HistoryStore.load()
                AppNotifications.notify(title: "IPA Ready", body: "\(scheme).ipa created at \(output)")
            } else if outcome.cancelled {
                state = .failure
                status = "Build cancelled."
                HistoryStore.add(HistoryEntry(scheme: scheme, path: path, outputFolder: output, date: Date(), result: "cancelled", ipaPath: nil))
                history = HistoryStore.load()
            } else {
                state = .failure
                status = outcome.message
                HistoryStore.add(HistoryEntry(scheme: scheme, path: path, outputFolder: output, date: Date(), result: "failure", ipaPath: nil))
                history = HistoryStore.load()
                AppNotifications.notify(title: "Build Failed", body: outcome.message)
            }
        }
    }

    func buildLast() {
        guard let last = recentProjects.first else { return }
        schemeName = last.scheme
        projectPath = last.path
        build()
    }

    func cancel() {
        guard isRunning else { return }
        status = "Cancelling…"
        BuildRunner.cancel()
    }
}
