import SwiftUI
import Combine

@MainActor final class LibraryModel: ObservableObject {
    @Published var games: [GameRecord] = []
    @Published var importing = false
    /// 0…1 while a copy is under way (the library's import bar shows it,
    /// LibraryMenuView.importBar); nil before the copy has begun (a file in
    /// iCloud Drive being brought down first).
    @Published private(set) var importProgress: Double?
    /// The file being imported (its name in Files), and how many more wait
    /// behind it (several handed over at once).
    @Published private(set) var importingName: String?
    @Published private(set) var importsWaiting = 0
    @Published var message: String?
    /// The title over `message` where it is not Zero EMU's own (12-15), put back to none with it.
    @Published var messageTitle: String?
    /// The game imported last (12-15): the shelf brings its card to the middle.
    @Published var lastImported: String?
    /// The import under way, to stop it (取消): the copy's task, and the
    /// coordinated read that may still be waiting for iCloud Drive.
    private var importWork: Task<GameRecord, Error>?
    private var importCoordinator: NSFileCoordinator?
    private var importCancelled = false
    /// Goes up with each 取消: imports waiting their turn then give up too.
    private var importRound = 0
    private let root = Storage.root
    private var indexURL: URL { root.appendingPathComponent("library.json") }

    /// Leftovers are cleared once per process: a library made again later
    /// (a scene reconnecting) could otherwise remove the file of an import
    /// still running in the first one.
    private static var clearedLeftovers = false
    init() {
        if !Self.clearedLeftovers {
            Self.clearedLeftovers = true
            let leftovers = ROMImporter.removeUnfinishedImports(root: root)
            if leftovers > 0 { NSLog("[library] removed %d unfinished import file(s)", leftovers) }
            // Move the console's storage into the Files folder now, before
            // anything can be put there by hand (Storage.consoleStorage()).
            _ = Storage.consoleStorage()
            // The shelf's prints go when memory runs short (a game running).
            #if os(iOS)
            CardPrintMemory.watch()
            #endif
        }
        // (12-18: whether the index was read: the cuts left from before are settled by it, left as they are without it.)
        var indexRead = false
        if FileManager.default.fileExists(atPath: indexURL.path) {
            do { games = try JSONDecoder().decode([GameRecord].self, from: Data(contentsOf: indexURL)); indexRead = true }
            catch {
                // 11-22: the index that cannot be read is kept beside it, under a name of its own, before anything is
                // written there (an import would put one record over all the others).
                let kept = root.appendingPathComponent("library-unreadable-\(Int(Date().timeIntervalSince1970)).json")
                try? FileManager.default.moveItem(at: indexURL, to: kept)
                NSLog("[library] the index could not be read: kept as %@", kept.lastPathComponent)
                message = String(localized: "游戏库索引读取失败，原文件已保留：\(error.localizedDescription)")
            }
        }
        if !Self.finishedLeftoverCuts {
            Self.finishedLeftoverCuts = true
            finishLeftoverCuts(indexRead: indexRead)
            importLeftWaiting()
        }
        refreshMetadataIfNeeded()
        // 铁皮盒: what the games already on the shelf bring (quietly: the
        // tin shows it as new when it is opened).
        TinBoxStore.shared.count(games.count)
    }
    private static var finishedLeftoverCuts = false
    /// Records imported before FoldArc read SMDH get their HOME Menu title,
    /// publisher and icon from the managed copy, once, in the background.
    private func refreshMetadataIfNeeded() {
        let stale = games.filter { ($0.metadataVersion ?? 0) < SMDH.metadataVersion }
        guard !stale.isEmpty else { return }
        let root = root
        Task { [weak self] in
            let refreshed = await Task.detached(priority: .utility) {
                stale.map { ROMImporter.refreshMetadata($0, root: root) }
            }.value
            self?.applyRefreshed(refreshed)
        }
    }
    private func applyRefreshed(_ refreshed: [GameRecord]) {
        let byID = Dictionary(refreshed.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let next = games.map { byID[$0.id] ?? $0 }
        guard next != games else { return }
        do {
            try Storage.write(next, to: indexURL)
            games = next
        } catch { message = String(localized: "更新游戏信息时遇到问题：\(error.localizedDescription)") }
    }
    func importROM(_ source: URL) async {
        // Parental controls' 导入软件 holds for every way in: the menu's 导入,
        // a file opened in Zero EMU from Files, AirDrop, Mail. A copy the
        // system handed over is ours, and goes.
        guard !ConsoleSettings.shared.parental.restrictImport else {
            if Self.isOwnInboxCopy(source) { try? FileManager.default.removeItem(at: source) }
            NSLog("[library] not imported (.%@): parental controls", source.pathExtension.lowercased())
            announce(String(localized: "家长控制限制了导入"))
            return
        }
        // 11-22: one at a time — a file handed over while another is being imported waits for it, not dropped.
        // (Its name is kept meanwhile: were FoldArc ended before its turn, the next start imports it.)
        let round = importRound
        noteWaiting(source, true)
        importsWaiting += 1
        // (12-18: no longer once 取消 is pressed, or once this task is cancelled — Task.sleep then throws at once,
        // and the loop went round without letting the import under way end.)
        while importing, round == importRound, !Task.isCancelled { try? await Task.sleep(for: .milliseconds(200)) }
        importsWaiting -= 1
        guard round == importRound else {
            // 取消 while it waited: it goes with the one under way.
            noteWaiting(source, false)
            if Self.isOwnInboxCopy(source) { try? FileManager.default.removeItem(at: source) }
            NSLog("[library] an import waiting its turn was cancelled")
            if importsWaiting == 0, !importing { flushMessages() }
            return
        }
        // (12-18: its task cancelled while another import is under way: it waits no longer; a file handed over stays
        // noted, for the next start to import it.)
        guard !importing else {
            NSLog("[library] an import waiting its turn stopped: its task was cancelled")
            return
        }
        importing = true
        importingName = source.lastPathComponent
        importCancelled = false
        importSerial += 1
        let serial = importSerial
        defer {
            importing = false; importProgress = nil; importingName = nil
            importWork = nil; importCoordinator = nil
            noteWaiting(source, false)
        }
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }
        // A file handed over by the system as a copy (AirDrop, Mail) arrives
        // in FoldArc's own Documents/Inbox; that copy is ours to clean up,
        // whether or not the import succeeds (a duplicate or a rejected file
        // used to leave it there). Files opened in place, and any file
        // elsewhere, are the user's own and never touched: only a file
        // directly inside this app's Inbox counts (15th round review: the
        // old test matched any path containing "/Documents/Inbox/", such as
        // a folder of that name in iCloud Drive).
        defer { if Self.isOwnInboxCopy(source) { try? FileManager.default.removeItem(at: source) } }
        do {
            let root = root
            let started = Date()
            let report: @Sendable (Double) -> Void = { [weak self] fraction in
                Task { @MainActor in if self?.importing == true, self?.importSerial == serial { self?.importProgress = fraction } }
            }
            // (Kept, so that 取消 can stop it: the copy checks its task as it
            // goes; the coordinator, a read still waiting for iCloud Drive.)
            let coordinator = NSFileCoordinator()
            importCoordinator = coordinator
            // A file the same size as one in the library is read through
            // once first: the same file again is said at once, before any
            // copy (or a full device's "no space" for a file that needs none).
            let known = Dictionary(grouping: games, by: \.byteCount).mapValues { Set($0.map(\.id)) }
            // (12-18: what ROMs and Icons hold before the copy: an import that does not end in the index takes away only
            // the copy and icon it made itself, never a file that was there before.)
            let before = Self.libraryFiles(in: root)
            let work = Task.detached(priority: .userInitiated) {
                try ROMImporter.copyCoordinated(source, into: root, coordinator: coordinator, known: known, progress: report)
            }
            importWork = work
            var record = try await work.value
            // 取消 as the copy came to its end: it still holds — the copy just
            // made goes again (unless the library had that file already).
            if importCancelled {
                if !games.contains(where: { $0.id == record.id }) { Self.removeMade(record, in: root, before: before) }
                throw CancellationError()
            }
            NSLog("[library] copied %lld bytes in %.1f s", record.byteCount, Date().timeIntervalSince(started))
            // 11-07: the original remembered (while its access is
            // still scoped), for the card's deletion to take it too.
            if !Self.isOwnInboxCopy(source), let bookmark = try? source.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil) {
                record.originBookmark = bookmark
                // (12-15: what the file was, for the deletion to know it again.)
                let values = try? source.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
                record.originBytes = values?.fileSize.map(Int64.init)
                record.originModified = values?.contentModificationDate
            }
            guard !games.contains(where: { $0.id == record.id }) else { throw ImportFailure.duplicate }
            let next = [record] + games
            do { try Storage.write(next, to: indexURL) } catch {
                // (12-18: the index not written: what this import made goes again, not left for nobody to list.)
                Self.removeMade(record, in: root, before: before)
                throw error
            }
            games = next
            lastImported = record.id
            let imported = AzaharSession.isCoreAvailable
                ? String(localized: "已导入「\(record.title)」（\(record.resolvedFormat.label)）。它就在卡带架中间，点一下插进掌机，再按「开启」。")
                : String(localized: "已导入 \(record.title)（\(record.resolvedFormat.label)）。这个构建没有附带运行核心，文件已保存到游戏库。")
            // 铁皮盒: a new game may bring something into the tin.
            let fresh = TinBoxStore.shared.count(next.count)
            announce(TinThing.arrivalLine(fresh, games: TinBoxStore.shared.games).map { imported + "\n\n" + $0 } ?? imported)
        } catch {
            // 取消: nothing to say (what was copied so far is gone with the
            // copy's own clean-up).
            let nsError = error as NSError
            if importCancelled || error is CancellationError || (nsError.domain == NSCocoaErrorDomain && nsError.code == NSUserCancelledError) {
                NSLog("[library] import cancelled (.%@)", source.pathExtension.lowercased())
                if importsWaiting == 0 { flushMessages() }
                return
            }
            // 11-07: which file, then why; the log
            // keeps the kind, not the name.
            let reason: String
            if case .notSoftware(let file)? = error as? ImportFailure { reason = file.kind }
            else if let failure = error as? ImportFailure { reason = "\(failure)" }
            else { reason = "\(nsError.domain) \(nsError.code)" }
            NSLog("[library] not imported (.%@): %@", source.pathExtension.lowercased(), reason)
            announce(ImportFailure.message(for: error, name: source.lastPathComponent))
        }
    }
    private var importSerial = 0
    /// 12-18: the names in ROMs and Icons, taken before an import's copy
    /// (nil for a folder that is there but could not be listed): removeMade.
    nonisolated static func libraryFiles(in root: URL) -> (roms: Set<String>?, icons: Set<String>?) {
        func names(_ folder: String) -> Set<String>? {
            let path = root.appendingPathComponent(folder, isDirectory: true).path
            guard FileManager.default.fileExists(atPath: path) else { return Set<String>() }
            return (try? FileManager.default.contentsOfDirectory(atPath: path)).map { Set($0) }
        }
        return (roms: names("ROMs"), icons: names("Icons"))
    }
    /// 12-18: an import that does not end in the index (取消 at the copy's
    /// end, the index not written): the copy and icon it made go again —
    /// only those not there `before` it (libraryFiles); unknown: nothing goes.
    nonisolated static func removeMade(_ record: GameRecord, in root: URL, before: (roms: Set<String>?, icons: Set<String>?)) {
        if before.roms?.contains(record.fileName) == false {
            try? FileManager.default.removeItem(at: root.appendingPathComponent("ROMs").appendingPathComponent(record.fileName))
        }
        if let icon = record.iconFileName, before.icons?.contains(icon) == false {
            try? FileManager.default.removeItem(at: root.appendingPathComponent("Icons").appendingPathComponent(icon))
        }
    }
    /// 取消 on the import bar: the file under way stops (its partial copy
    /// goes), and so do the ones waiting behind it.
    func cancelImport() {
        guard importing else { return }
        NSLog("[library] 取消: the import under way stops, %d waiting with it", importsWaiting)
        importCancelled = true
        importRound += 1
        importWork?.cancel()
        importCoordinator?.cancel()
    }
    /// What each import of a batch said (several files handed over at once),
    /// said together once the last of them is done: one message no longer
    /// replaces another unseen, and why the second of five was turned away
    /// is not lost under "imported" for the fifth.
    private var batch: [String] = []
    private func announce(_ line: String) {
        batch.append(line)
        if importsWaiting == 0 || !importing { flushMessages() }
    }
    private func flushMessages() {
        guard !batch.isEmpty else { return }
        let lines = batch
        batch = []
        let text = lines.joined(separator: "\n\n")
        // (Under a message not seen yet, not over it.)
        if let unseen = message, !unseen.isEmpty, unseen != text { message = unseen + "\n\n" + text } else { message = text }
    }
    /// The files of this app's Inbox waiting their turn, by name (the
    /// container's path can change between launches): were FoldArc ended
    /// before their turn came, they are imported at the next start, and
    /// their copies do not stay behind in Files (On My iPhone › Zero EMU ›
    /// Inbox) for nobody to clear.
    private static let waitingKey = "FoldArc.import.waiting"
    private func noteWaiting(_ url: URL, _ on: Bool) {
        guard Self.isOwnInboxCopy(url) else { return }
        let name = url.lastPathComponent
        var names = UserDefaults.standard.stringArray(forKey: Self.waitingKey) ?? []
        if on { if !names.contains(name) { names.append(name) } } else { names.removeAll { $0 == name } }
        UserDefaults.standard.set(names, forKey: Self.waitingKey)
    }
    /// Once per process, as the library loads: what was left waiting.
    /// 12-18: each name stays noted until its own import is done with it
    /// (importROM takes it out then), so that FoldArc ended again on the way
    /// loses none of those behind it; only names whose file is gone go now.
    private func importLeftWaiting() {
        let names = UserDefaults.standard.stringArray(forKey: Self.waitingKey) ?? []
        guard !names.isEmpty else { return }
        let inbox = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("Inbox", isDirectory: true)
        let left = names.map { inbox.appendingPathComponent($0) }.filter { FileManager.default.fileExists(atPath: $0.path) }
        if left.isEmpty { UserDefaults.standard.removeObject(forKey: Self.waitingKey) } else { UserDefaults.standard.set(left.map(\.lastPathComponent), forKey: Self.waitingKey) }
        guard !left.isEmpty else { return }
        NSLog("[library] %d file(s) handed over before were still waiting: imported now", left.count)
        Task { @MainActor [weak self] in
            for url in left { await self?.importROM(url) }
        }
    }
    /// True for a file directly inside this app's Documents/Inbox.
    nonisolated static func isOwnInboxCopy(_ url: URL) -> Bool {
        let inbox = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Inbox", isDirectory: true)
            .resolvingSymlinksInPath().standardizedFileURL
        return url.resolvingSymlinksInPath().standardizedFileURL.deletingLastPathComponent().path == inbox.path
    }
    func remove(_ record: GameRecord) {
        do {
            let next = games.filter { $0.id != record.id }
            try Storage.write(next, to: indexURL)
            games = next
            // Remove only the managed copy (and its extracted icon), never the
            // original user-selected file.
            let copy = root.appendingPathComponent("ROMs").appendingPathComponent(record.fileName)
            // A session left suspended ends with the software; the instant-save
            // slot stays, as save data does (importing the same file again
            // finds it).
            SaveStates.removeResume(for: copy)
            try FileManager.default.removeItem(at: copy)
            if let icon = record.iconFileName {
                try? FileManager.default.removeItem(at: root.appendingPathComponent("Icons").appendingPathComponent(icon))
            }
        } catch { message = String(localized: "移除时遇到问题：\(error.localizedDescription)") }
    }

    // MARK: 删除 (the names say "cut" from the scissors it began as)

    /// A card deleted on the shelf: its game leaves the library at once; its copy
    /// and icon wait in `Cut/` while 撤销 is offered, then go (`finishCut`), and
    /// (11-07) the file it was imported from in Files with them; the game's own
    /// save data stay. (移除 in 数据管理 leaves the original where it is.)
    struct CutGame: Equatable {
        var record: GameRecord
        /// Where it stood in the library (撤销 puts it back there).
        var position: Int
    }
    private var cutFolder: URL { root.appendingPathComponent("Cut", isDirectory: true) }
    private func copyURL(_ record: GameRecord) -> URL { root.appendingPathComponent("ROMs").appendingPathComponent(record.fileName) }
    private func iconURL(_ icon: String) -> URL { root.appendingPathComponent("Icons").appendingPathComponent(icon) }

    func cut(_ record: GameRecord) -> CutGame? {
        guard let position = games.firstIndex(where: { $0.id == record.id }) else { return nil }
        let fm = FileManager.default
        let copy = copyURL(record), parked = cutFolder.appendingPathComponent(record.fileName)
        do {
            try fm.createDirectory(at: cutFolder, withIntermediateDirectories: true)
            try? fm.removeItem(at: parked)
            if fm.fileExists(atPath: copy.path) { try fm.moveItem(at: copy, to: parked) }
            let next = games.filter { $0.id != record.id }
            do { try Storage.write(next, to: indexURL) } catch {
                // The index could not be written: the copy goes back where it was.
                try? fm.moveItem(at: parked, to: copy)
                throw error
            }
            if let icon = record.iconFileName {
                let parkedIcon = cutFolder.appendingPathComponent("icon-" + icon)
                try? fm.removeItem(at: parkedIcon)
                try? fm.moveItem(at: iconURL(icon), to: parkedIcon)
            }
            games = next
            NSLog("[library] a card cut (%d left; 撤销 offered)", next.count)
            return CutGame(record: record, position: position)
        } catch {
            message = String(localized: "删除时遇到问题，游戏还在游戏库里：\(error.localizedDescription)")
            return nil
        }
    }
    /// 撤销: the game back in its place, its copy and icon where they were.
    /// 12-18: true once the game is in the library again (or was already).
    /// False when it is not: its copy could not be put back, or is nowhere
    /// (the record goes back only with its copy), or the index was not
    /// written (the copy and icon then go back to `Cut/`, as the cut left
    /// them). The message says why; 撤销 can be tried again.
    @discardableResult func undoCut(_ cut: CutGame) -> Bool {
        let fm = FileManager.default
        let copy = copyURL(cut.record), parked = cutFolder.appendingPathComponent(cut.record.fileName)
        // Imported again meanwhile: that one stays, the parked copy goes.
        guard !games.contains(where: { $0.id == cut.record.id }) else { finishCut(cut); return true }
        var movedCopy = false
        if fm.fileExists(atPath: parked.path) {
            do { try fm.moveItem(at: parked, to: copy); movedCopy = true } catch {
                message = String(localized: "撤销时遇到问题：\(error.localizedDescription)")
                return false
            }
        }
        guard fm.fileExists(atPath: copy.path) else {
            message = String(localized: "撤销时遇到问题：\(CocoaError(.fileNoSuchFile).localizedDescription)")
            return false
        }
        var movedIcon = false
        if let icon = cut.record.iconFileName {
            movedIcon = (try? fm.moveItem(at: cutFolder.appendingPathComponent("icon-" + icon), to: iconURL(icon))) != nil
        }
        var next = games
        next.insert(cut.record, at: min(cut.position, next.count))
        do {
            try Storage.write(next, to: indexURL)
            games = next
            NSLog("[library] cut undone")
            return true
        } catch {
            // (12-18: the copy and icon back where the cut had put them: the cut stands as it was, 撤销 still offered.)
            if movedCopy { try? fm.moveItem(at: copy, to: parked) }
            if movedIcon, let icon = cut.record.iconFileName { try? fm.moveItem(at: iconURL(icon), to: cutFolder.appendingPathComponent("icon-" + icon)) }
            message = String(localized: "撤销时遇到问题：\(error.localizedDescription)")
            return false
        }
    }
    /// The cut stands: the parked copy and icon go, and the suspended
    /// session (as 移除 drops it), unless the game is back in the library.
    func finishCut(_ cut: CutGame) {
        let fm = FileManager.default
        let gone = !games.contains(where: { $0.id == cut.record.id })
        if gone { SaveStates.removeResume(for: copyURL(cut.record)) }
        try? fm.removeItem(at: cutFolder.appendingPathComponent(cut.record.fileName))
        if let icon = cut.record.iconFileName { try? fm.removeItem(at: cutFolder.appendingPathComponent("icon-" + icon)) }
        // 11-07: the file the
        // game was imported from goes too (the user's own file in Files),
        // once 撤销's time is over; a record without a bookmark (imported
        // before, or handed over as a copy) has nothing to delete.
        if gone, let bookmark = cut.record.originBookmark {
            // Off the main thread: the coordination waits on whoever holds
            // the file (iCloud Drive still bringing it down or syncing it,
            // another app with it open), and the library froze meanwhile —
            // also at the moment FoldArc left the screen or a game started.
            // Given a little time to finish if FoldArc goes to the background.
            let title = cut.record.title
            let bytes = cut.record.originBytes, modified = cut.record.originModified
            #if os(iOS)
            let background = UIApplication.shared.beginBackgroundTask(withName: "FoldArc.delete-original")
            #endif
            Task.detached(priority: .utility) { [self] in
                let outcome = LibraryModel.deleteOriginal(bookmark, of: title, bytes: bytes, modified: modified)
                await MainActor.run {
                    // (12-16: where the original stays, the library says so)
                    self.originalStays(outcome, of: title)
                    #if os(iOS)
                    UIApplication.shared.endBackgroundTask(background)
                    #endif
                }
            }
        }
    }
    /// 12-16: what became of the original (deleteOriginal), for the library to say where it stays after the cut's
    /// bar said it went with the game.
    /// (12-18: `unverified`: no size and date noted at its import, so the
    /// file there cannot be told from another put in its place: it stays.)
    enum OriginalOutcome: Equatable, Sendable { case deleted, notThere, changed, unverified, failed(String) }
    /// 12-18: whether deleting the card takes the file it was imported from
    /// (and the cut's bar says so): only a record with that file's bookmark,
    /// size and date — deleteOriginal keeps any other's.
    nonisolated static func takesOriginal(_ record: GameRecord) -> Bool {
        record.originBookmark != nil && record.originBytes != nil && record.originModified != nil
    }
    /// The imported file in Files deleted by its bookmark, under file
    /// coordination (it may be in iCloud Drive). Logged either way (12-16:
    /// and what became of it returned).
    /// 12-15: only while it is still the file imported — its size and its
    /// date as they were then (12-18: without both, as records from before
    /// have, it stays: nothing tells it from another file put in its place).
    /// Another file where it was (that one moved or deleted, another put in
    /// its place, or it was changed since) stays.
    @discardableResult nonisolated static func deleteOriginal(_ bookmark: Data, of title: String, bytes: Int64?, modified: Date?) -> OriginalOutcome {
        guard let bytes, let modified else {
            NSLog("[library] the original of %@ has no size and date from its import: left", title); return .unverified
        }
        var stale = false
        guard let url = try? URL(resolvingBookmarkData: bookmark, options: [], relativeTo: nil, bookmarkDataIsStale: &stale) else {
            NSLog("[library] the original of %@ is not where it was: nothing to delete", title); return .notThere
        }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        var coordinationError: NSError?
        var failure: Error?
        var other = false
        NSFileCoordinator().coordinate(writingItemAt: url, options: .forDeleting, error: &coordinationError) { target in
            let now = try? target.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
            let sameSize = now?.fileSize.map(Int64.init) == bytes
            // (Two seconds: the clock of a drive formatted for other systems.)
            let sameDate = now?.contentModificationDate.map { abs($0.timeIntervalSince(modified)) <= 2 } ?? false
            guard sameSize, sameDate else { other = true; return }
            do { try FileManager.default.removeItem(at: target) } catch { failure = error }
        }
        if other {
            NSLog("[library] the file where the original of %@ was is not the one imported (size or date): left", title)
            return .changed
        } else if let problem = failure ?? coordinationError {
            NSLog("[library] the original of %@ could not be deleted: %@", title, problem.localizedDescription)
            return .failed(problem.localizedDescription)
        } else {
            NSLog("[library] the original of %@ deleted from Files (.%@)", title, url.pathExtension.lowercased())
            return .deleted
        }
    }
    /// 12-16: the original left in Files after the cut's bar said it went with the game: said in the library (its
    /// messages wait while a game or a sheet is up).
    private func originalStays(_ outcome: OriginalOutcome, of title: String) {
        let text: String
        switch outcome {
        case .changed: text = String(localized: "「\(title)」的原文件没有删：它跟导入时不一样了，还留在「文件」里。")
        case .failed(let why): text = String(localized: "「\(title)」的原文件没能删掉，还留在「文件」里：\(why)")
        case .deleted, .notThere, .unverified: return
        }
        if let earlier = message, !earlier.isEmpty { message = earlier + "\n\n" + text } else { message = text }
    }
    /// Cuts FoldArc ended before they were finished (within 撤销's few
    /// seconds): finished now, once per process, as the library loads.
    /// 12-18: by what the index says (settleLeftoverCuts): one the app ended
    /// before the index was written goes back; nothing goes while the index
    /// could not be read.
    private func finishLeftoverCuts(indexRead: Bool) {
        let done = Self.settleLeftoverCuts(in: root, games: indexRead ? games : nil)
        for name in done.finished where !name.hasPrefix("icon-") {
            SaveStates.removeResume(for: root.appendingPathComponent("ROMs").appendingPathComponent(name))
        }
        guard !(done.putBack.isEmpty && done.finished.isEmpty && done.kept.isEmpty) else { return }
        NSLog("[library] cuts left from before: %d file(s) put back, %d finished, %d left as they are", done.putBack.count, done.finished.count, done.kept.count)
    }
    /// 12-18: the files cuts left in `Cut/` (a game's copy, and its icon as
    /// "icon-" + its name), each by the index (`games`; nil: not read). Still
    /// listed and missing where it belongs (the app ended between the move
    /// and the index): put back. No longer listed: finished (deleted; the
    /// caller drops the copy's 继续上次). The index not read, or the file in
    /// both places: left as it is — and so is one that cannot be moved or
    /// deleted. Returns the names by what became of them.
    nonisolated static func settleLeftoverCuts(in root: URL, games: [GameRecord]?) -> (putBack: [String], finished: [String], kept: [String]) {
        let fm = FileManager.default
        let cut = root.appendingPathComponent("Cut", isDirectory: true)
        var putBack: [String] = [], finished: [String] = [], kept: [String] = []
        for name in (try? fm.contentsOfDirectory(atPath: cut.path)) ?? [] {
            let parked = cut.appendingPathComponent(name)
            let icon: String? = name.hasPrefix("icon-") ? String(name.dropFirst("icon-".count)) : nil
            let home = icon.map { root.appendingPathComponent("Icons").appendingPathComponent($0) } ?? root.appendingPathComponent("ROMs").appendingPathComponent(name)
            let listed: Bool? = games.map { list in list.contains { icon == nil ? $0.fileName == name : $0.iconFileName == icon } }
            if listed == nil || fm.fileExists(atPath: home.path) {
                kept.append(name)
            } else if listed == true {
                if (try? fm.moveItem(at: parked, to: home)) != nil { putBack.append(name) } else { kept.append(name) }
            } else {
                if (try? fm.removeItem(at: parked)) != nil { finished.append(name) } else { kept.append(name) }
            }
        }
        return (putBack: putBack, finished: finished, kept: kept)
    }
}

@MainActor final class DemoSession: ObservableObject {
    @Published var state = DemoState()
    @Published var paused = false
    @Published private(set) var sleeping = false
    @Published private(set) var showTouchCoordinates = false
    @Published var status = String(localized: "方向键移动 · 点击下屏设置信标 · A 传送")
    @Published private(set) var held: Set<PadButton> = []
    /// When a real core is attached, inputs go to it and the demo stops
    /// interpreting them; pause/sleep/suspend still gate it the same way.
    @Published var core: AzaharSession? {
        didSet {
            if oldValue !== core {
                releaseAll(); applyCorePause()
                core?.set3DDepth(Stereo3D.percent(slider: depth3D))
            }
            if core != nil, coreWait != nil { coreWait = nil }
        }
    }
    /// PS-03: a game was asked for and its core is not running yet, or could
    /// not start: the screens are black and say so (CoreWaitScreen), the
    /// demo's world holds still and takes no keys, and nothing of the
    /// demo's is saved or read for it. Set by the play view; gone once the
    /// core is attached.
    enum CoreWait: Equatable { case starting, failed }
    @Published var coreWait: CoreWait?
    /// The demo's own world is what the keys and the screens are for: no
    /// core, and none being waited for.
    private var demoLive: Bool { core == nil && coreWait == nil }
    /// The 3D slider, 0…1 in steps of 0.1, kept like the slider's position on
    /// a real console (Stereo3D). The core gets it as its 3D factor; the demo
    /// draws its stars in red/cyan depth.
    @Published private(set) var depth3D = DemoSession.startingDepth
    /// Where the slider starts: where it was left, or down while parental
    /// controls keep 3D off (round 23).
    nonisolated static var startingDepth: Double { ParentalControls.stored().restrict3D ? 0 : Stereo3D.storedSlider }
    /// MIC held: the core's microphone hears a breath; in the demo the breath
    /// blows the ship upwards. Or a breath on the iPhone's own
    /// microphone while this console listens (MicListener).
    @Published private(set) var micBlowing = false
    /// The MIC hole held (touch), and a breath on the iPhone's microphone.
    private var micHeld = false
    private var micAir = false
    /// Why this console listens to the iPhone's microphone.
    private var micReasons: Set<String> = []
    private var micAirWatch: AnyCancellable?
    /// One of the console's built-in programs (系统设置, the first-time
    /// setup) runs on this console (round 23): the demo's world holds still,
    /// the keys work the program's cursor (`menuInput`), the Circle Pad, MIC
    /// and 3D slider are still read (its tests show them).
    @Published private(set) var runningApp: ConsoleApp?
    /// PS-15: that program was opened from the menu over software (POWER
    /// still saves the software and leaves; it does not just close it).
    @Published private(set) var runningOverSoftware = false
    /// The Circle Pad pushed most of the way in one direction works a menu's
    /// cursor like the D-pad (as on the handheld's own menus).
    private var stickMenuDirection: PadButton?
    private var analog = Point(x: 0, y: 0)
    private var camera = Point(x: 0, y: 0)
    private var digitalDirections: Set<PadButton> = []
    private var transient: [PadButton: Date] = [:]
    private var lastTick = Date()
    /// Time the demo has run that `state` does not carry yet (round 22).
    /// Most frames move only the clock, and publishing that made every view
    /// watching the session (the play view, the console) evaluate its body
    /// again 60 times a second, demo or game alike, with nothing changed on
    /// the screens (idle demo, 10-30 sample: SwiftUI's graph updates took
    /// over a quarter of the main thread). The clock goes into the state with
    /// the next change that shows, and into what `save()` writes.
    private var unshownSeconds = 0.0
    // A closed lid is a separate pause reason. Opening it must not undo an
    // explicit pause, a HOME menu pause, or a background suspension.
    private var requestedPause = false
    private var suspended = false
    private var saveURL: URL { Storage.root.appendingPathComponent("demo-checkpoint.json") }

    /// While the HOME menu is open the console's keys work the menu (round
    /// 17): the D-pad moves the cursor, A decides, B goes back. Returns true
    /// when the menu took the key; nothing reaches the game meanwhile.
    var menuInput: ((PadButton, Bool) -> Bool)?
    private var menuDirections: Set<PadButton> = []

    func press(_ key: PadButton, down: Bool) {
        if let menuInput, menuInput(key, down) { return }
        // PS-03: the game is starting: its keys are not the demo's.
        if core == nil, coreWait != nil { return }
        // Round 34: 连发 — a key that has it on, held, is let go and pressed
        // again by itself (turboTick) until it is let go; this first press
        // goes through as any does.
        if down {
            if !paused, turboHeld[key] == nil, ConsoleSettings.shared.turbo.isOn(key) { turboHold(key, at: Date()) }
        } else {
            turboLetGo(key)
        }
        deliver(key, down: down)
    }
    /// A key going down or up at the game, or at the demo (the menu and a
    /// game still starting have had their say): from `press`, and from 连发.
    private func deliver(_ key: PadButton, down: Bool) {
        if let core {
            // START/SELECT are game buttons on a real console; HOME pauses.
            guard !paused else { return }
            if down { held.insert(key) } else { held.remove(key) }
            // 11-07 (按键点屏): A B X Y tap the touch screen instead,
            // in software that has it on (a key let go always lets go of both).
            if KeyTaps.keys.contains(key), core.keyTaps || !down {
                core.keyTap(key, down: down)
                if down { return }
            }
            if down, KeyTaps.keys.contains(key) { core.keyWithoutTaps() }
            core.setButton(key, pressed: down)
            return
        }
        if key == .start {
            guard !sleeping && !suspended else { return }
            if down && !held.contains(.start) {
                setPaused(!paused); held.insert(.start)
            } else if !down { held.remove(.start) }
            return
        }
        guard !paused else { return }
        if down {
            let inserted = held.insert(key).inserted
            if inserted { action(key) }
        } else { held.remove(key) }
    }

    // MARK: 连发 (round 34)

    /// A key held that has 连发 on: when it was pressed, whether it is down
    /// at the game now, and the presses it has given.
    private struct TurboHold { var since: Date; var down: Bool; var presses: Int }
    private var turboHeld: [PadButton: TurboHold] = [:]
    /// Fires when the next of them is to go up or down again.
    private var turboTimer: Timer?
    #if DEBUG
    /// DEBUG: the key 连发 last turned over and its presses so far ("l 3"),
    /// "up" after them once it is let go: PlayView's mark for the UI tests.
    @Published private(set) var turboTrace = ""
    #endif
    private func turboHold(_ key: PadButton, at now: Date) {
        turboHeld[key] = TurboHold(since: now, down: true, presses: 1)
        #if DEBUG
        NSLog("[turbo] %@ held (%@)", key.rawValue, ConsoleSettings.shared.turbo.speed.rawValue)
        turboTrace = "\(key.rawValue) 1"
        #endif
        scheduleTurbo(now)
    }
    private func turboLetGo(_ key: PadButton) {
        guard let hold = turboHeld.removeValue(forKey: key) else { return }
        #if DEBUG
        NSLog("[turbo] %@ let go after %ld presses", key.rawValue, hold.presses)
        turboTrace = "\(key.rawValue) \(hold.presses) up"
        #else
        _ = hold
        #endif
        if turboHeld.isEmpty { turboTimer?.invalidate(); turboTimer = nil }
    }
    private func turboLetGoAll() {
        turboHeld.removeAll()
        turboTimer?.invalidate(); turboTimer = nil
    }
    /// The keys held turned over as far as `now` says (the timer's time; the
    /// checks give theirs). A key whose 连发 was turned off meanwhile is just
    /// held from then on, down at the game until it is let go.
    func turboTick(_ now: Date = Date()) {
        let turbo = ConsoleSettings.shared.turbo
        for key in turboHeld.keys.sorted(by: { $0.rawValue < $1.rawValue }) {
            guard var hold = turboHeld[key] else { continue }
            let on = turbo.isOn(key)
            let down = on ? turbo.isDown(heldFor: now.timeIntervalSince(hold.since)) : true
            if down != hold.down {
                hold.down = down
                if down { hold.presses += 1 }
                turboHeld[key] = hold
                deliver(key, down: down)
                #if DEBUG
                if down { NSLog("[turbo] %@ pressed again (%ld)", key.rawValue, hold.presses); turboTrace = "\(key.rawValue) \(hold.presses)" }
                #endif
            }
            if !on { turboHeld[key] = nil }
        }
        scheduleTurbo(now)
    }
    private func scheduleTurbo(_ now: Date) {
        turboTimer?.invalidate(); turboTimer = nil
        let turbo = ConsoleSettings.shared.turbo
        let changes = turboHeld.values.map { $0.since.addingTimeInterval(turbo.nextChange(after: now.timeIntervalSince($0.since))) }
        guard let next = changes.min() else { return }
        // (A millisecond past the turn, so that the time read then is on its far side.)
        let timer = Timer(fire: next.addingTimeInterval(0.001), interval: 0, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.turboTick() }
        }
        timer.tolerance = 0.002
        // Common modes: also while a finger is on a slider or a list.
        RunLoop.main.add(timer, forMode: .common)
        turboTimer = timer
    }
    /// The keys 连发 is turning over now (the checks read it).
    var turboKeysHeld: Set<PadButton> { Set(turboHeld.keys) }

    func keyboard(_ key: PadButton) {
        if core != nil {
            // Hardware keyboard taps become a short press on the real core.
            press(key, down: true)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in self?.press(key, down: false) }
            return
        }
        guard demoLive else { return }
        if key == .start { press(.start, down: true); press(.start, down: false); return }
        guard !paused else { return }
        transient[key] = Date().addingTimeInterval(0.12)
        action(key)
    }
    private func action(_ key: PadButton) {
        if key == .a {
            let before = state.collected
            state.activate()
            // The demo's sounds (round 21): the jump, a star caught.
            if core == nil { ConsoleSounds.shared.play(state.collected > before ? .star : .teleport) }
        }
        if key == .x { state.beacon = state.target; status = String(localized: "信标已对准星星，按 A 传送") }
        if key == .y { state.beacon = Point(x: 0.5, y: 0.5); status = String(localized: "信标回到中心") }
        if key == .l || key == .zl { state.beacon.x = max(0, state.beacon.x - 0.08); status = String(localized: "L / ZL：信标左移") }
        if key == .r || key == .zr { state.beacon.x = min(1, state.beacon.x + 0.08); status = String(localized: "R / ZR：信标右移") }
        if core == nil, [.x, .y, .l, .zl, .r, .zr].contains(key) { ConsoleSounds.shared.play(.beacon) }
        if key == .select { showTouchCoordinates.toggle(); status = String(localized: "SELECT：切换下屏坐标显示") }
    }
    func tick(_ now: Date) {
        let delta = now.timeIntervalSince(lastTick)
        lastTick = now
        // PS-14: not under a game (its keys are the core's; the demo's ship
        // moving unseen published the state 60 times a second), nor while
        // one starts (PS-03).
        guard !paused, runningApp == nil, demoLive else { return }
        transient = transient.filter { $0.value > now }
        // Worked out on a copy and published only when what the screens show
        // has changed (see unshownSeconds).
        var next = state
        next.seconds += unshownSeconds
        next.tick(delta: delta, buttons: held.union(transient.keys).union(digitalDirections), analog: analog)
        if core == nil, next.collected > state.collected { ConsoleSounds.shared.play(.star) }
        let dt = max(0, min(delta, 0.05))
        next.beacon = Point(x: next.beacon.x + camera.x * dt * 0.45, y: next.beacon.y + camera.y * dt * 0.45).clamped
        if micBlowing && core == nil { next.player = Point(x: next.player.x, y: next.player.y - dt * 0.24).clamped }
        var shown = next
        shown.seconds = state.seconds
        if shown == state {
            unshownSeconds = next.seconds - state.seconds
        } else {
            unshownSeconds = 0
            state = next
        }
    }
    func setDepth3D(_ value: Double) {
        // Parental controls can keep the slider down (round 23).
        let value = ConsoleSettings.shared.parental.restrict3D ? 0 : value
        let stepped = Double(Stereo3D.percent(slider: value)) / 100
        guard stepped != depth3D else { return }
        depth3D = stepped
        UserDefaults.standard.set(stepped, forKey: Stereo3D.defaultsKey)
        core?.set3DDepth(Stereo3D.percent(slider: stepped))
        if demoLive { status = stepped > 0 ? String(localized: "3D 滑块：深度 \(Int(stepped * 100))%（红蓝眼镜）") : String(localized: "3D 滑块：关") }
    }
    /// The MIC hole held or let go.
    func setMicBlowing(_ value: Bool) {
        micHeld = value
        applyMic()
    }
    /// This console listens to the iPhone's
    /// microphone for `reason` (相机's 闪闪, 麦克风测试, the software), or no
    /// longer does; a breath on it is the MIC held.
    func listenMic(_ reason: String, _ on: Bool) {
        let changed = on ? micReasons.insert(reason).inserted : micReasons.remove(reason) != nil
        guard changed else { return }
        MicListener.shared.want("\(ObjectIdentifier(self).hashValue):\(reason)", on)
        if micReasons.isEmpty {
            micAirWatch = nil
            if micAir { micAir = false; applyMic() }
        } else if micAirWatch == nil {
            micAirWatch = MicListener.shared.$blowing.removeDuplicates().sink { [weak self] blowing in
                MainActor.assumeIsolated {
                    self?.micAir = blowing
                    self?.applyMic()
                }
            }
        }
    }
    /// 11-06: a program of the console's own
    /// (相机's 闪闪, 麦克风测试) hears MIC with software suspended under the
    /// menu too (that pause swallowed it); the software is not told then.
    private func applyMic() {
        let blowing = (micHeld || micAir) && (!paused || runningApp != nil)
        guard blowing != micBlowing else { return }
        micBlowing = blowing
        #if DEBUG
        NSLog("[mic] the console's MIC %@ (%@%@)", blowing ? "blows" : "is quiet", micHeld ? "the hole held" : "", micAir ? " a breath on the iPhone" : "")
        #endif
        if runningApp == nil || !blowing { core?.setMicBlowing(blowing) }
        if blowing && demoLive && runningApp == nil { status = String(localized: "MIC：吹气，飞船被吹向上方") }
    }
    func setAnalog(_ point: Point) {
        // 系统设置 › 摇杆 shows the stick as held (round 23).
        StickProbe.shared.report(point)
        if menuIsOpen, let menuInput, !StickProbe.shared.active {
            // A menu is up: pushed most of the way, the stick is a D-pad
            // press (once per push); the game gets nothing meanwhile.
            let direction = Self.menuDirection(point)
            if direction != stickMenuDirection, let direction { _ = menuInput(direction, true) }
            stickMenuDirection = direction
            if analog != Point(x: 0, y: 0) { analog = Point(x: 0, y: 0); core?.setCirclePad(analog) }
            return
        }
        stickMenuDirection = nil
        // The dead zone from 系统设置 › 摇杆 (round 23).
        let tuned = StickTuning.apply(point, deadzone: ConsoleSettings.shared.stickDeadzone)
        analog = paused ? Point(x: 0, y: 0) : tuned
        core?.setCirclePad(analog)
    }
    /// The direction of a stick pushed past 0.6 (y grows downwards, as
    /// the finger's drag), else nil.
    nonisolated static func menuDirection(_ point: Point) -> PadButton? {
        guard hypot(point.x, point.y) > 0.6 else { return nil }
        if abs(point.x) > abs(point.y) { return point.x > 0 ? .right : .left }
        return point.y > 0 ? .down : .up
    }
    /// The console's HOME and POWER as assistive access names them.
    var homeKeyLabel: String { runningApp.map { String(localized: "HOME 退出\($0.title)") } ?? String(localized: "HOME 暂停菜单") }
    var powerKeyLabel: String {
        // (PS-15: over software, POWER saves it and leaves, whatever program is up.)
        if let runningApp, !runningOverSoftware { return String(localized: "POWER 关闭\(runningApp.title)") }
        return String(localized: "POWER 保存进度并回到游戏库")
    }
    /// Starts or ends one of the console's built-in programs on it.
    func runApp(_ app: ConsoleApp?, overSoftware: Bool = false) {
        let over = app != nil && overSoftware
        if runningOverSoftware != over { runningOverSoftware = over }
        guard runningApp != app else { return }
        releaseAll()
        runningApp = app
        lastTick = Date()
    }
    func setCamera(_ point: Point) {
        camera = paused ? Point(x: 0, y: 0) : point
        core?.setCStick(camera)
    }
    /// The menu takes every key while it is open, releases included, so a
    /// release tells whether it is open without doing anything.
    private var menuIsOpen: Bool { menuInput?(.up, false) ?? false }
    func setDirections(_ keys: Set<PadButton>) {
        if menuIsOpen, let menuInput {
            // Each direction newly pressed is one step of the cursor; the
            // game gets no directions meanwhile.
            for key in keys.subtracting(menuDirections) { _ = menuInput(key, true) }
            menuDirections = keys
            if !digitalDirections.isEmpty { digitalDirections = []; core?.setDirections([]) }
            return
        }
        menuDirections = []
        digitalDirections = paused ? [] : keys
        core?.setDirections(digitalDirections)
    }
    func releaseAll() {
        turboLetGoAll()
        held.removeAll(); transient.removeAll(); digitalDirections.removeAll()
        analog = Point(x: 0, y: 0); camera = Point(x: 0, y: 0)
        micHeld = false
        if micBlowing { micBlowing = false; core?.setMicBlowing(false) }
        if let core {
            for key in PadButton.allCases { core.setButton(key, pressed: false) }
            core.setCirclePad(analog); core.setCStick(camera); core.setTouch(nil, pressed: false)
        }
    }
    private func applyCorePause() {
        guard let core else { return }
        if paused { core.pause() } else { core.resume() }
    }
    func setPaused(_ value: Bool) {
        requestedPause = value
        releaseAll(); paused = requestedPause || sleeping || suspended; lastTick = Date()
        applyCorePause()
    }
    func setLidClosed(_ value: Bool) {
        guard sleeping != value else { return }
        releaseAll(); sleeping = value
        paused = requestedPause || sleeping || suspended; lastTick = Date()
        applyCorePause()
    }
    func setSuspended(_ value: Bool) {
        guard suspended != value else { return }
        releaseAll(); suspended = value
        paused = requestedPause || sleeping || suspended; lastTick = Date()
        applyCorePause()
    }
    func touch(_ point: Point) {
        guard !paused, demoLive else { return }
        // 系统设置 › 触摸屏's correction (round 23).
        state.touch(ConsoleSettings.shared.touch.apply(point))
        if core == nil { ConsoleSounds.shared.play(.beacon) }
        status = String(localized: "信标已放置，按 A 传送")
    }
    /// `done`: whether it was saved (PS-08: 撤销 is offered then).
    func save(done: ((Bool) -> Void)? = nil) {
        if let core {
            status = String(localized: "正在保存即时存档…")
            core.saveState { [weak self] result in
                switch result {
                case .success(let bytes): self?.status = String(localized: "即时存档已保存（\(ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file))）")
                case .failure(let error): self?.status = String(localized: "即时存档失败：\(CoreProblem.text(error))")
                }
                if case .success = result { done?(true) } else { done?(false) }
            }
            return
        }
        // PS-03: the game is still starting: nothing of it to save, and the
        // demo's progress is not its.
        guard coreWait == nil else {
            status = String(localized: "游戏还没启动好，现在没有可保存的进度")
            done?(false)
            return
        }
        var saved = state
        saved.seconds += unshownSeconds
        do { try Storage.write(saved, to: saveURL); status = String(localized: "演示进度已保存到本机"); done?(true) }
        catch { status = String(localized: "保存失败：\(error.localizedDescription)"); done?(false) }
    }
    /// `done`: whether it was read (PS-08: 撤销 is offered then).
    func restore(done: ((Bool) -> Void)? = nil) {
        if let core {
            guard core.hasSavedState else { status = String(localized: "这个游戏还没有即时存档"); done?(false); return }
            status = String(localized: "正在读取即时存档…")
            releaseAll()
            core.loadState { [weak self] result in
                switch result {
                case .success: self?.status = String(localized: "已读取即时存档")
                case .failure(let error): self?.status = String(localized: "读取即时存档失败：\(CoreProblem.text(error))")
                }
                if case .success = result { done?(true) } else { done?(false) }
            }
            return
        }
        guard coreWait == nil else {
            status = String(localized: "游戏还没启动好，现在没有可读取的进度")
            done?(false)
            return
        }
        do {
            let loaded = try JSONDecoder().decode(DemoState.self, from: Data(contentsOf: saveURL))
            guard loaded.isValid else { status = String(localized: "演示存档无效，未加载"); done?(false); return }
            releaseAll(); state = loaded; unshownSeconds = 0; lastTick = Date(); status = String(localized: "已读取演示进度")
            done?(true)
        } catch { status = String(localized: "没有可读取的演示存档"); done?(false) }
    }
}

/// PS-20: what went wrong with the core or a save state, in the player's
/// words. FoldArc's own refusals (AzaharSession) are written for the player
/// already, and the system's file errors come in the system's language;
/// the host's (FALibretroCore, English, for the log) are put in words here.
/// The original stays in the log.
enum CoreProblem {
    static func text(_ error: Error) -> String {
        let error = error as NSError
        if error.domain == "FoldArc.LibretroCore" {
            switch error.code {
            case 1, 2, 3, 4: return String(localized: "运行核心没能载入。")
            case 5: return String(localized: "这个游戏文件没能载入：文件可能不完整或已损坏。")
            case 10: return String(localized: "游戏还没有运行。")
            case 11: return String(localized: "游戏还没准备好，暂时没有可保存的进度（刚开始时会这样，稍等一下再试）。")
            case 12: return String(localized: "核心没能把进度存下来。")
            case 13, 14: return String(localized: "这份进度读不进去：可能来自别的游戏，或者另一个版本的 Zero EMU。")
            case 20...29: return String(localized: "图形渲染没能启动。")
            default: return String(localized: "核心出了问题（代码 \(error.code)）。")
            }
        }
        if (error.domain == NSCocoaErrorDomain && error.code == NSFileWriteOutOfSpaceError)
            || (error.domain == NSPOSIXErrorDomain && error.code == Int(ENOSPC)) {
            // (The iPad's words where the app runs; the unit checks build this file alone, for the Mac.)
            #if canImport(UIKit)
            return PadLayoutGate.says(String(localized: "iPad 的存储空间不够了。"), else: String(localized: "iPhone 的存储空间不够了。"))
            #else
            return String(localized: "iPhone 的存储空间不够了。")
            #endif
        }
        return error.localizedDescription
    }
    /// The host reported no state at all (code 11: the game has not run a frame yet).
    static func noState(_ error: Error) -> Bool {
        let error = error as NSError
        return error.domain == "FoldArc.LibretroCore" && error.code == 11
    }
}

// MARK: - 铁皮盒 (what is in the tin; the tin itself is TinBox.swift)

extension TinThing {
    var title: String {
        switch self {
        case .redFlower: return String(localized: "小红花印章")
        case .lollipop: return String(localized: "棒棒糖")
        case .musicBox: return String(localized: "八音盒")
        case .gridPaper: return String(localized: "作业本格子纸")
        case .schoolDays: return String(localized: "自行车、书包、落叶")
        case .playthings: return String(localized: "作业本、墨水、毽子、纸风车、铁皮青蛙")
        }
    }
    /// What it is for.
    var use: String {
        switch self {
        case .redFlower: return String(localized: "便签里可以盖：在便签的笔里选小红花，点一下纸就盖上一朵。")
        case .lollipop: return String(localized: "相册里编辑照片时的贴画。")
        case .musicBox: return String(localized: "在这里转一转，放金卡带短片里的那段小曲。声音大小跟着掌机的音量。")
        case .gridPaper: return String(localized: "便签的纸里多一种：撕下一张以后，隔几张就是一张作业本格子纸。")
        case .schoolDays: return String(localized: "相册里编辑照片时的三张贴画。")
        case .playthings: return String(localized: "铅笔盒托盘下面两层里的五样东西，都能贴到盒盖上。")
        }
    }
    /// What the message of its coming calls it.
    var arrival: String {
        switch self {
        case .redFlower: return String(localized: "一枚小红花印章")
        case .lollipop: return String(localized: "一根棒棒糖")
        case .musicBox: return String(localized: "一个八音盒")
        case .gridPaper: return String(localized: "一沓作业本格子纸")
        case .schoolDays: return String(localized: "自行车、书包和落叶三张贴画")
        case .playthings: return String(localized: "作业本、墨水、毽子、纸风车和铁皮青蛙")
        }
    }
    /// The message when `things` came with the `games`-th game (nil: nothing came): in the words of the box the look
    /// shows, and with that box's things (BoxKind.arrivalLine), where the app runs; the unit checks build this file
    /// without the boxes, for the Mac.
    static func arrivalLine(_ things: [TinThing], games: Int) -> String? {
        #if canImport(UIKit)
        return BoxKind.shown.arrivalLine(things, games: games)
        #else
        guard !things.isEmpty else { return nil }
        let list = things.map(\.arrival).joined(separator: String(localized: "、"))
        return String(localized: "卡带架上有 \(games) 张游戏了：铅笔盒里多了\(list)。点游戏库角落的铅笔盒看。")
        #endif
    }
}

/// What is in the tin, kept between visits; which things are new since it
/// was last opened.
@MainActor final class TinBoxStore: ObservableObject {
    static let shared = TinBoxStore()
    private static let keptKey = "FoldArc.tin.kept", unseenKey = "FoldArc.tin.unseen"
    @Published private(set) var kept: Set<TinThing>
    @Published private(set) var unseen: Set<TinThing>
    /// The player's own games on the shelf, as last counted.
    @Published private(set) var games = 0
    /// A debug build's `--foldarc-tin-games=<n>`: the tin is counted as
    /// for so many games, and nothing it gains is kept (the tests').
    static let fixedGames: Int? = {
        #if DEBUG
        for argument in ProcessInfo.processInfo.arguments where argument.hasPrefix("--foldarc-tin-games=") {
            return Int(argument.dropFirst("--foldarc-tin-games=".count))
        }
        #endif
        return nil
    }()

    private init() {
        if Self.fixedGames == nil {
            let defaults = UserDefaults.standard
            kept = Set((defaults.stringArray(forKey: Self.keptKey) ?? []).compactMap { TinThing(rawValue: $0) })
            unseen = Set((defaults.stringArray(forKey: Self.unseenKey) ?? []).compactMap { TinThing(rawValue: $0) })
        } else {
            kept = []
            unseen = []
        }
    }
    /// The library holds `count` games of the player's own: what that
    /// brings and was not in the tin yet comes in, and is returned.
    @discardableResult func count(_ count: Int) -> [TinThing] {
        let games = Self.fixedGames ?? count
        if self.games != games { self.games = games }
        let fresh = TinThing.brought(byGames: games).filter { !kept.contains($0) }
        guard !fresh.isEmpty else { return [] }
        kept.formUnion(fresh)
        unseen.formUnion(fresh)
        store()
        NSLog("[tin] %d games: %@ into the tin", games, fresh.map(\.rawValue).joined(separator: ", "))
        return fresh
    }
    func has(_ thing: TinThing) -> Bool { kept.contains(thing) }
    /// The tin has been looked into: nothing in it is new any more.
    func seenAll() {
        guard !unseen.isEmpty else { return }
        unseen = []
        store()
    }
    private func store() {
        guard Self.fixedGames == nil else { return }
        UserDefaults.standard.set(kept.map(\.rawValue).sorted(), forKey: Self.keptKey)
        UserDefaults.standard.set(unseen.map(\.rawValue).sorted(), forKey: Self.unseenKey)
    }
}
