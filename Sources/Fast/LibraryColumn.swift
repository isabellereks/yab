import AppKit
import SwiftUI

// Arc's Library, over the whole column, which widens for it: a rail of its
// sections down the left, each a big mark in the space's color over its
// name, the one open on a plate; the open one's list on the right, under
// its own search and Filter. Back and the gift at the rail's foot. Measured
// on Arc 2026-12-11 (the user's side-by-side): the column 414 wide, the
// rail 107, a section's plate 97 by 79 on a pitch of 100, rows on 56.
//
// Yab has most of what Arc's has: Downloads, Archived Tabs (the tabs tidied
// away and the ones closed, Tidy.swift), Boosts, Spaces, and Media as the
// pictures among the downloads. Easels Yab doesn't make.

enum LibrarySection: String, CaseIterable, Identifiable, Equatable {
    case media, downloads, easels, spaces, boosts, archived

    var id: String { rawValue }

    var title: String {
        switch self {
        case .media: return "Media"
        case .downloads: return "Downloads"
        case .easels: return "Easels"
        case .spaces: return "Spaces"
        case .boosts: return "Boosts"
        case .archived: return "Archived Tabs"
        }
    }

    /// The search's words: Arc's says "Archive" for Archived Tabs.
    var searchWords: String {
        "Search " + (self == .archived ? "Archive" : title) + "..."
    }

    var symbol: String {
        switch self {
        case .media: return "photo.on.rectangle.angled"
        case .downloads: return "arrow.down.circle"
        case .easels: return "rectangle.and.pencil.and.ellipsis"
        case .spaces: return "rectangle.on.rectangle.angled"
        case .boosts: return "paintbrush.pointed"
        case .archived: return "archivebox"
        }
    }
}

extension Browser {
    /// Arc's Library column, measured 2026-12-11.
    static let libraryWidth: CGFloat = 418 // design: Arc's Library column

    /// The column's width now: its setting, or the Library's while it is open.
    var columnWide: CGFloat {
        library == nil ? prefs.sideWidth : max(prefs.sideWidth, Self.libraryWidth)
    }

    /// The foot's corner button: the Library opened, or closed again.
    func toggleLibrary() {
        showLibrary(library == nil ? (Self.lastLibrary ?? .archived) : nil)
    }

    /// Opened or closed, the column widening or narrowing on the curve the
    /// column itself comes and goes on, the page carried by the render
    /// server (Reshape), as Arc's Library slides open. From one section to
    /// another at once.
    func showLibrary(_ section: LibrarySection?) {
        guard (library == nil) != (section == nil) else {
            library = section
            return
        }
        Reshape.pace = .arrive
        withAnimation(Reshape.Pace.arrive.animation) { library = section }
    }

    /// The section open last, opened again, as Arc's Library does.
    @MainActor static var lastLibrary: LibrarySection?
}

struct LibraryColumn: View {
    @ObservedObject var browser: Browser
    @ObservedObject var loot: Loot
    @ObservedObject var archive = LibraryArchive.shared
    @Environment(\.tone) private var tone
    @State private var boosts: [BoostRecord] = []
    @State private var words = ""
    @State private var oldestFirst = false

    static let rail: CGFloat = 115 // design: Arc's Library rail
    static let pitch: CGFloat = 100 // design: Arc's section pitch
    static let plate = CGSize(width: 97, height: 79) // design: Arc's section plate
    static let rowHeight: CGFloat = 56 // design: Arc's Library rows
    static let bar: CGFloat = 36 // design: Arc's Library search, as tall as the URL bar

    init(browser: Browser) {
        self.browser = browser
        loot = browser.loot
    }

    private var section: LibrarySection { browser.library ?? .archived }

    var body: some View {
        HStack(spacing: 0) {
            rail
                .frame(width: Self.rail)
            pane
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .background(Palette.ink.opacity(0.035)) // design: Arc's pane, a shade under the rail
        }
        .onAppear { readBoosts(); archive.load() }
        .onChange(of: browser.library) { _, now in
            words = ""
            if let now { Browser.lastLibrary = now }
            if now == .boosts { readBoosts() }
        }
    }

    // MARK: - the rail

    private var rail: some View {
        VStack(spacing: 0) {
            // Under the lights, which stay in their corner.
            Color.clear.frame(height: Metrics.strip)
            Spacer(minLength: 0)
            VStack(spacing: Self.pitch - Self.plate.height) {
                ForEach(LibrarySection.allCases) { one in
                    LibraryTile(section: one, open: one == section) { browser.showLibrary(one) }
                }
            }
            Spacer(minLength: 0)
            HStack {
                LibraryFootDoor(symbol: "arrow.left", tip: "Back to Space") { browser.showLibrary(nil) }
                Spacer(minLength: 0)
                LibraryFootDoor(symbol: "gift", tip: "Invite a Friend") {
                    SettingsWindow.shared.show(.inviteFriends, for: browser)
                }
            }
            .padding(.horizontal, 8)
            .padding(.bottom, SideBar.margin)
        }
    }

    // MARK: - the pane

    private var pane: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                search
                filter
            }
            .padding(.horizontal, 8)
            .frame(height: Metrics.strip)
            ScrollView(.vertical) {
                LazyVStack(alignment: .leading, spacing: 0) {
                    list
                }
                .padding(.horizontal, 8)
                .padding(.bottom, SideBar.margin)
            }
            .scrollIndicators(.never)
        }
    }

    private var search: some View {
        HStack(spacing: 8) {
            Symbol("magnifyingglass", size: 15)
                .foregroundStyle(Palette.muted(on: tone))
            TextField(section.searchWords, text: $words)
                .textFieldStyle(.plain)
                .font(.system(size: 14)) // design: Arc's Library type, measured 2026-12-11
                .foregroundStyle(Palette.ink)
        }
        .padding(.horizontal, 12)
        .frame(height: Self.bar)
        .background(RoundedRectangle(cornerRadius: SideBar.radius, style: .continuous).fill(Palette.ink.opacity(0.06))) // design: Arc's Library search
    }

    private var filter: some View {
        Menu {
            Picker("Sort", selection: $oldestFirst) {
                Text("Newest First").tag(false)
                Text("Oldest First").tag(true)
            }
            .pickerStyle(.inline)
        } label: {
            HStack(spacing: 6) {
                Symbol("line.3.horizontal.decrease.circle", size: 15)
                Text("Filter")
                    .font(.system(size: 14)) // design: Arc's Library type, measured 2026-12-11
            }
            .foregroundStyle(Palette.ink)
            .padding(.horizontal, 10)
            .frame(height: Self.bar)
            .background(RoundedRectangle(cornerRadius: SideBar.radius, style: .continuous).fill(Palette.ink.opacity(0.06))) // design: Arc's Library search
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
    }

    private func found(_ text: String) -> Bool {
        let want = words.trimmingCharacters(in: .whitespaces).lowercased()
        return want.isEmpty || text.lowercased().contains(want)
    }

    private func ordered<T>(_ items: [T], by date: (T) -> Date) -> [T] {
        items.sorted { oldestFirst ? date($0) < date($1) : date($0) > date($1) }
    }

    @ViewBuilder private var list: some View {
        switch section {
        case .archived:
            let tabs = ordered(archive.all.filter { found($0.label + " " + $0.url.absoluteString) }, by: \.at)
            if tabs.isEmpty { quiet(words.isEmpty ? "Tabs you close or tidy away come here" : "Nothing archived says that") }
            ForEach(Array(tabs.prefix(1000).enumerated()), id: \.element.id) { index, tab in
                if index == 0 || Browser.day(tabs[index - 1].at) != Browser.day(tab.at) { heading(Browser.day(tab.at)) }
                let host = tab.url.host() ?? ""
                LibraryRow(title: tab.label, detail: Address.pretty(tab.url)) {
                    Mark(icon: archive.icon(tab),
                         letter: host.first.map { String($0).uppercased() } ?? "", size: 16)
                } act: {
                    _ = browser.open(tab.url, foreground: true)
                    archive.remove(tab)
                    browser.showLibrary(nil)
                }
            }
        case .downloads:
            let kept = ordered(loot.kept.filter { found($0.name + " " + $0.from) }, by: \.date)
            if kept.isEmpty { quiet(words.isEmpty ? "What you download comes here" : "No download says that") }
            ForEach(Array(kept.prefix(300).enumerated()), id: \.element.id) { index, keep in
                if index == 0 || Browser.day(kept[index - 1].date) != Browser.day(keep.date) { heading(Browser.day(keep.date)) }
                LibraryRow(title: keep.name, detail: keep.stillThere ? keep.from : "Moved or deleted", faded: !keep.stillThere) {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: keep.path))
                        .resizable()
                } act: {
                    guard keep.stillThere else { return }
                    NSWorkspace.shared.open(URL(fileURLWithPath: keep.path))
                }
                .contextMenu {
                    Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: keep.path)]) }
                        .disabled(!keep.stillThere)
                }
            }
        case .media:
            let pictures = ordered(loot.kept.filter { $0.stillThere && Self.isPicture($0.path) && found($0.name) }, by: \.date)
            if pictures.isEmpty { quiet(words.isEmpty ? "Pictures you download come here" : "No picture says that") }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) { // design: Arc's media grid
                ForEach(pictures.prefix(300)) { keep in
                    LibraryPicture(path: keep.path)
                        .onTapGesture { NSWorkspace.shared.open(URL(fileURLWithPath: keep.path)) }
                        .contextMenu {
                            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: keep.path)]) }
                        }
                }
            }
            .padding(.top, 4)
        case .easels:
            quiet("Yab doesn't make easels")
        case .spaces:
            let spaces = browser.spaces.filter { $0.id != Space.mailID && found($0.name) }
            ForEach(spaces) { space in
                let count = browser.tabCount(in: space.id)
                LibraryRow(title: space.name, detail: count == 1 ? "1 tab" : "\(count) tabs", lit: space.id == browser.spaceID) {
                    SpaceMark(icon: space.icon, size: 15)
                        .foregroundStyle(Palette.spaceIcon(on: tone, current: true))
                } act: {
                    browser.showLibrary(nil)
                    browser.switchSpace(to: space.id)
                }
                .contextMenu {
                    Button("Edit Space…") {
                        SettingsWindow.shared.show(.spaces, for: browser)
                        SettingsWindow.shared.model?.open(space: space.id.uuidString)
                    }
                }
            }
        case .boosts:
            let shown = boosts.filter { found($0.name + " " + $0.sites.joined(separator: " ")) }
            if shown.isEmpty { quiet(words.isEmpty ? "Boosts you make come here" : "No boost says that") }
            ForEach(shown) { boost in
                LibraryRow(title: boost.name, detail: boost.sites.isEmpty ? "Every site" : boost.sites.joined(separator: ", "), faded: !boost.enabled) {
                    Symbol("paintbrush.pointed", size: 13)
                        .foregroundStyle(Palette.spaceIcon(on: tone, current: true))
                } act: {
                    SettingsWindow.shared.show(.boosts, for: browser)
                    SettingsWindow.shared.model?.open(boost: boost.id)
                }
            }
        }
    }

    private func heading(_ words: String) -> some View {
        Text(words)
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundStyle(Palette.muted(on: tone))
            .padding(.horizontal, 4)
            .padding(.top, 8)
            .padding(.bottom, 4)
    }

    private func quiet(_ words: String) -> some View {
        Text(words)
            .font(.system(size: 13))
            .foregroundStyle(Palette.faint(on: tone))
            .padding(.horizontal, 4)
            .padding(.top, 12)
    }

    private func readBoosts() {
        boosts = ((try? BoostLibrary(root: Store.file("boosts")).records()) ?? [])
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    static func isPicture(_ path: String) -> Bool {
        ["png", "jpg", "jpeg", "gif", "webp", "heic", "svg", "tiff", "avif", "mp4", "mov"]
            .contains((path as NSString).pathExtension.lowercased())
    }
}

extension Browser {
    /// How many tabs a space holds, the one on screen or a parked one.
    func tabCount(in space: UUID) -> Int {
        space == spaceID ? tabs.count : (parked[space]?.tabs.count ?? 0)
    }
}

/// One of the rail's sections: its mark in the space's color over its name,
/// the open one on a plate and its name in the ink.
private struct LibraryTile: View {
    let section: LibrarySection
    let open: Bool
    let act: () -> Void
    @State private var hovering = false
    @Environment(\.tone) private var tone

    var body: some View {
        Button(action: act) {
            VStack(spacing: 4) {
                // Arc's marks: 26 across, the space's color let down.
                Symbol(section.symbol, size: 20)
                    .foregroundStyle(Palette.spaceIcon(on: tone, current: true).opacity(0.7)) // design: Arc's Library marks, measured 2026-12-11
                    .frame(height: 26)
                Text(section.title)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(open ? Palette.ink : Palette.muted(on: tone))
                    .lineLimit(1)
            }
            .frame(width: LibraryColumn.plate.width, height: LibraryColumn.plate.height)
            .background {
                if open || hovering {
                    RoundedRectangle(cornerRadius: 12, style: .continuous) // design: Arc's section plate
                        .fill(open ? Palette.ink.opacity(0.07) : Palette.hover(on: tone)) // design: Arc's section plate
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

/// Back and the gift, at the rail's foot.
private struct LibraryFootDoor: View {
    let symbol: String
    let tip: String
    let act: () -> Void
    @State private var hovering = false
    @Environment(\.tone) private var tone

    var body: some View {
        Button(action: act) {
            Symbol(symbol, size: 15)
                .foregroundStyle(Palette.muted(on: tone))
                .frame(width: 30, height: 30)
                .background {
                    if hovering { RoundedRectangle(cornerRadius: SideBar.radius, style: .continuous).fill(Palette.hover(on: tone)) }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .keyTip(tip)
    }
}

/// One of a section's rows: its mark, its title over where it is from.
private struct LibraryRow<Mark: View>: View {
    let title: String
    var detail: String? = nil
    var faded = false
    var lit = false
    @ViewBuilder let mark: () -> Mark
    let act: () -> Void
    @State private var hovering = false
    @Environment(\.tone) private var tone

    var body: some View {
        Button(action: act) {
            HStack(spacing: 14) { // design: Arc's Library row, the title 44 in
                mark()
                    .frame(width: 16, height: 16)
                    .padding(.leading, 6)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 14)) // design: Arc's Library type, measured 2026-12-11
                        .foregroundStyle(Palette.ink)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    if let detail {
                        Text(detail)
                            .font(.system(size: 12.5))
                            .foregroundStyle(Palette.muted(on: tone))
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                }
                Spacer(minLength: 0)
            }
            .opacity(faded ? 0.55 : 1)
            .padding(.horizontal, 8)
            .frame(height: LibraryColumn.rowHeight)
            .background {
                if hovering || lit {
                    RoundedRectangle(cornerRadius: SideBar.radius, style: .continuous)
                        .fill(lit ? Palette.wash(on: tone) : Palette.hover(on: tone))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

/// A picture among the downloads, square, as Arc's Media has them.
private struct LibraryPicture: View {
    let path: String
    @State private var image: NSImage?

    var body: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let image {
                    Image(nsImage: image).resizable().scaledToFill()
                } else {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: path)).resizable().scaledToFit().padding(12)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: Radius.small, style: .continuous))
            .task(id: path) {
                let url = URL(fileURLWithPath: path)
                image = await Task.detached(priority: .utility) {
                    NSImage(contentsOf: url).map { Self.thumb($0) }
                }.value
            }
    }

    nonisolated private static func thumb(_ image: NSImage) -> NSImage {
        let side: CGFloat = 240 // design: a thumbnail's pixels
        let size = image.size
        guard size.width > side || size.height > side else { return image }
        let scale = side / max(size.width, size.height)
        let target = NSSize(width: size.width * scale, height: size.height * scale)
        let out = NSImage(size: target)
        out.lockFocus()
        image.draw(in: NSRect(origin: .zero, size: target))
        out.unlockFocus()
        return out
    }
}
