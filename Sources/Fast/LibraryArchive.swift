import AppKit
import CryptoKit
import Foundation

// Archived Tabs, as Arc keeps them: every tab closed or tidied away, with
// when, kept on disk for two months, newest first in the Library. ⌘⇧T's
// ghosts are a dozen and gone at quit; this is the long list.
//
// Arc's own archive comes in once, the first time it is read: its items
// (StorableArchiveItems.json, its tabs' addresses, titles and when each was
// archived) and their icons (ArchiveItemsFaviconCache, a 32 point PNG
// named by the MD5 of the item's id), copied, Arc's files only read.

struct ArchivedTab: Codable, Identifiable, Equatable {
    let id: String
    let url: URL
    let title: String
    let at: Date
    /// An icon of its own, copied from Arc's archive: its file's name.
    var icon: String?

    var label: String { title.isEmpty ? Address.pretty(url) : title }
}

@MainActor
final class LibraryArchive: ObservableObject {
    static let shared = LibraryArchive()

    @Published private(set) var all: [ArchivedTab] = []

    /// Two months, as long as Arc's had kept the user's.
    static let kept: TimeInterval = 60 * 24 * 3600 // design: two months, in seconds

    nonisolated static var file: URL { Store.file("archive.json") }
    nonisolated static var icons: URL { Store.file("archive-icons") }
    private static let arcFolder = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Arc", isDirectory: true)
    private static let importedKey = "library.arcImported"

    private var loaded = false
    private var iconCache: [String: NSImage] = [:]

    /// Read once, Arc's brought in the first time.
    func load() {
        guard !loaded else { return }
        loaded = true
        if let data = try? Data(contentsOf: Self.file),
           let list = try? JSONDecoder().decode([ArchivedTab].self, from: data) {
            all = list
        }
        if !Store.settings.bool(forKey: Self.importedKey) {
            Store.settings.set(true, forKey: Self.importedKey)
            let mine = all
            Task.detached(priority: .utility) {
                let arc = Self.readArc()
                await MainActor.run {
                    let known = Set(mine.map(\.id))
                    self.all = (self.all + arc.filter { !known.contains($0.id) }).sorted { $0.at > $1.at }
                    self.save()
                }
            }
        }
        trim()
    }

    /// Tabs just closed or tidied, onto the list.
    func add(_ ghosts: [Browser.Ghost]) {
        load()
        let fresh = ghosts.filter { ghost in
            let scheme = ghost.url.scheme?.lowercased() ?? ""
            return scheme == "http" || scheme == "https"
        }.map { ArchivedTab(id: $0.id.uuidString, url: $0.url, title: $0.title, at: $0.at) }
        guard !fresh.isEmpty else { return }
        all = (fresh.reversed() + all)
        trim()
        save()
    }

    /// Brought back: off the list, as Arc's goes when reopened.
    func remove(_ tab: ArchivedTab) {
        all.removeAll { $0.id == tab.id }
        save()
    }

    func icon(_ tab: ArchivedTab) -> NSImage? {
        if let name = tab.icon {
            if let made = iconCache[name] { return made }
            let image = NSImage(contentsOf: Self.icons.appendingPathComponent(name))
            if let image { iconCache[name] = image }
            return image
        }
        let host = tab.url.host() ?? ""
        return PlaceTileView.picture(.site(host))
    }

    private func trim() {
        let since = Date().addingTimeInterval(-Self.kept)
        let before = all.count
        all.removeAll { $0.at < since }
        if all.count != before { save() }
    }

    private func save() {
        let list = all
        Task.detached(priority: .utility) {
            guard let data = try? JSONEncoder().encode(list) else { return }
            try? FileManager.default.createDirectory(at: Self.file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? data.write(to: Self.file, options: .atomic)
        }
    }

    /// Arc's archive, its icons copied beside Yab's list.
    nonisolated private static func readArc() -> [ArchivedTab] {
        let source = arcFolder.appendingPathComponent("StorableArchiveItems.json")
        guard let data = try? Data(contentsOf: source),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let items = root["items"] as? [Any] else { return [] }
        // Arc's dates count from 2001, as Foundation's reference date does.
        let fileManager = FileManager.default
        try? fileManager.createDirectory(at: icons, withIntermediateDirectories: true)
        let arcIcons = arcFolder.appendingPathComponent("ArchiveItemsFaviconCache", isDirectory: true)
        var out: [ArchivedTab] = []
        for case let item as [String: Any] in items {
            guard let sidebar = item["sidebarItem"] as? [String: Any],
                  let id = sidebar["id"] as? String,
                  let tab = (sidebar["data"] as? [String: Any])?["tab"] as? [String: Any],
                  let address = tab["savedURL"] as? String, let url = URL(string: address),
                  let archived = item["archivedAt"] as? Double else { continue }
            let title = tab["savedTitle"] as? String ?? ""
            let name = Insecure.MD5.hash(data: Data(id.utf8)).map { String(format: "%02x", $0) }.joined()
            var icon: String?
            let from = arcIcons.appendingPathComponent(name)
            if fileManager.fileExists(atPath: from.path) {
                let to = icons.appendingPathComponent(name + ".png")
                if !fileManager.fileExists(atPath: to.path) { try? fileManager.copyItem(at: from, to: to) }
                icon = name + ".png"
            }
            out.append(ArchivedTab(id: "arc." + id, url: url, title: title,
                                   at: Date(timeIntervalSinceReferenceDate: archived), icon: icon))
        }
        return out
    }
}
