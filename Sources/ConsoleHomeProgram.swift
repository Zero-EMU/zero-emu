import SwiftUI
import Combine

// The console's menu as a program on the handheld (round 26). In the library
// a pinch brings the console closer, the shelf of cards shrinks away as it
// comes, and at the closest the console is gone into: the handheld fills the
// screen with its own menu on its two LCDs — the menu the console on the
// stage shows (ConsoleHomeTopArt, ConsoleHomeBottomArt in ConsoleStage3D.swift)
// — worked there with the touch screen and the console's keys: the D-pad
// moves the cursor, A or a second tap opens, B lets go of the cursor. The
// card in the slot starts from it (开启 / 继续上次 / 重新开始); HOME or POWER
// goes back to the library, as from the console's other programs.
//
// Round 30: it is the one menu
// everywhere, as a handheld has one. 相机, 设置, 游戏记录, 主题 and 说明书 open
// in place on the handheld (PlayView), not back in the library. HOME in a
// game brings the same menu up over the suspended software: the card's tile
// is the software (继续游戏 / 关闭软件), a row of small icons along the top
// holds what only means something with software running, and the programs
// can be used while it waits. Round 31: 设置 and 导入 in place too (they
// closed the software first); 游玩模式 is the eighth tile, and the small
// icons are only 保存进度, 读取进度 and 屏幕亮度, each named.

/// What the menu asks the library to open.
enum ConsoleHomeRequest: Equatable {
    case item(ConsoleHomeItem, ConsoleHomeAction)
    /// The first-time setup (the console is not set up yet).
    case setup
    /// One of the small icons along the top (round 30, software suspended).
    case shortcut(ConsoleHomeShortcut)
}

/// A question the menu asks before it does something it cannot undo
/// (round 30: closing the suspended software).
struct ConsoleHomeDialog {
    var title: String
    var message: String
    var confirm: String
    /// Round 31: nil for a notice (what an import said): one button, and B
    /// or a touch beside it reads it too.
    var cancel: String? = String(localized: "取消")
    var action: () -> Void
}

/// PS-08: 撤销 offered for a moment after 保存进度 or 读取进度 (the play
/// view keeps its time and what it puts back).
struct ConsoleHomeUndo {
    var text: String
    var symbol: String
    var undo: () -> Void
}

/// The cursor on the console's menu, kept between the console on the stage
/// and the program: going into the console, it is where it was.
@MainActor enum ConsoleHomeCursor {
    static var selection: ConsoleHomeItem?
}

@MainActor final class ConsoleHomeProgram: ObservableObject {
    @Published private(set) var selection: ConsoleHomeItem?
    /// One of the small icons along the top chosen instead (round 30).
    @Published private(set) var shortcut: ConsoleHomeShortcut?
    /// What it opens (LibraryView: software, a program, a page of the library).
    var open: (ConsoleHomeRequest) -> Void = { _ in }
    /// Back to the library (HOME and POWER do it on the console; a phone,
    /// whose display the menu covers, has a button for it); with software
    /// suspended, back to the software.
    var leave: () -> Void = {}
    /// The library's software (for the card in the slot).
    var games: [GameRecord] = []
    /// Round 30: the software suspended under the menu (HOME in a game):
    /// its card is the first tile; nil on the menu alone.
    @Published var suspended: GameCardInfo?
    /// The small icons along the top (round 32: 游戏笔记 and 屏幕亮度 with
    /// nothing suspended; 保存进度 and 读取进度 before them over software).
    @Published var shortcuts: [ConsoleHomeShortcut] = ConsoleHomeShortcut.idle
    /// 按键点屏 for the suspended software (its small icon shows it).
    @Published var keyTaps = false
    /// 倍速 of the suspended software.
    @Published var speed: Double = 1
    /// The 存档位 the suspended game uses (its small icon names it).
    @Published var slot = 1
    /// Round 32: the page of tiles (two rows of four each).
    @Published private(set) var page = 0
    /// A question over the touch screen (closing the software).
    @Published var dialog: ConsoleHomeDialog?
    @Published var dialogFocus = "dialog.cancel"
    /// The question over the whole display instead of in the touch screen:
    /// the menu on LCDs too small to read a question in (a phone's 掌机模式).
    @Published var dialogOverDisplay = false
    /// Something was opened: the program is on its way out.
    private var opened = false
    /// PS-08: 撤销 for what a small icon just did (保存进度, 读取进度).
    @Published var undo: ConsoleHomeUndo?
    /// 12-02 放大's HOME is up (PlayView): the console's keys and a
    /// controller move the cursor by what it shows — the row of shortcuts,
    /// the programs four by two, its two buttons — not by the small HOME's
    /// pages (from 游戏记录 up went to 继续).
    var bigCursor = false
    /// On 放大's HOME: the cursor on its left button (关闭软件, or the
    /// demo's 返回游戏库) rather than 继续; the card is chosen for both.
    @Published private(set) var leaveChosen = false
    /// The column the cursor came down from onto those buttons (up again: there).
    private var bigColumn: Int?

    init() {
        // (The library's cursor on 导入, which this menu does not have: 卡带.)
        let carried = ConsoleHomeCursor.selection
        selection = (carried == nil || carried == .importFiles) ? .card : carried
        if let selection { page = ConsoleHomeLayout.page(of: selection, onHandheld: true) }
    }
    /// The menu is up again after what it opened came back to it (round 30:
    /// 相机 and the others open in place and come back to the menu).
    func reopen(selecting item: ConsoleHomeItem? = nil) {
        opened = false
        dialog = nil
        leaveChosen = false
        refreshRow()
        if let item { selection = item; shortcut = nil; page = ConsoleHomeLayout.page(of: item, onHandheld: true) }
    }
    /// Back from what a small icon opened (round 31: 屏幕亮度): onto it.
    func reopen(shortcut item: ConsoleHomeShortcut) {
        opened = false
        dialog = nil
        leaveChosen = false
        refreshRow()
        guard shortcuts.contains(item) else { return }
        shortcut = item
        selection = nil
    }
    /// The whole row this menu could have; 系统设置 › 主菜单顶上的按键 may
    /// leave some out (11-15).
    private var row: [ConsoleHomeShortcut] = ConsoleHomeShortcut.idleAll
    /// The row again as 主菜单顶上的按键 has it now (back from 系统设置).
    private func refreshRow() {
        let now = ConsoleHomeShortcut.shown(row)
        guard now != shortcuts else { return }
        shortcuts = now
        if let current = shortcut, !now.contains(current) { shortcut = nil; selection = .card }
    }
    /// HOME brings the menu up over suspended software: the cursor on it
    /// (the row as many as there can be: the menu leaves out what
    /// 主菜单顶上的按键 has off).
    func showSuspended(_ card: GameCardInfo, shortcuts row: [ConsoleHomeShortcut]) {
        suspended = card
        self.row = row
        self.shortcuts = ConsoleHomeShortcut.shown(row)
        selection = .card
        shortcut = nil
        dialog = nil
        opened = false
        leaveChosen = false
    }

    /// The menu as the console shows it: the card in the slot as the library
    /// keeps it (FoldArc.insertedCard, how far out), the clock, the battery.
    var state: ConsoleHomeState {
        var state = ConsoleHomeState()
        state.selection = selection
        state.shortcut = shortcut
        let defaults = UserDefaults.standard
        let id = defaults.string(forKey: "FoldArc.insertedCard") ?? ""
        let out = defaults.double(forKey: "FoldArc.insertedCardOut")
        state.shortcuts = shortcuts
        state.keyTaps = keyTaps
        state.speed = speed
        state.speedLocked = !ProAccess.isPro
        state.slot = slot
        state.page = page
        if let suspended {
            state.card = suspended
            state.suspended = true
        } else if let card = Self.card(id: id, games: games) {
            if out < 0.0001 { state.card = card } else { state.looseTitle = card.title }
            if let game = games.first(where: { $0.id == id }) {
                state.coreMissing = !AzaharSession.isCoreAvailable
                if AzaharSession.isCoreAvailable { state.resumeDate = SaveStates.resumeDate(for: Self.file(for: game)) }
            }
        }
        state.minute = Int(Date().timeIntervalSince1970 / 60)
        state.battery = BatteryLight.shared.level
        state.charging = BatteryLight.shared.pluggedIn
        state.setupPending = !ConsoleSettings.shared.setupDone
        state.onHandheld = true
        return state
    }
    static func card(id: String, games: [GameRecord]) -> GameCardInfo? {
        if id == LaunchPlan.demoCardID { return GameCardInfo(title: "Orbit Garden", subtitle: String(localized: "原创演示 · 内置"), icon: nil, isDemo: true, id: id) }
        // A 典藏卡带's card (its films play as a program; here it shows as the card in the slot), while its purchase is owned.
        if let cartridge = Cartridge(rawValue: id) { return ProAccess.cartridges.contains(cartridge) ? GameCardInfo.card(for: cartridge) : nil }
        guard !id.isEmpty, let game = games.first(where: { $0.id == id }) else { return nil }
        return GameCardInfo(title: game.title, subtitle: game.publisher ?? game.resolvedFormat.label, icon: GameIconCache.image(named: game.iconFileName), isDemo: false, id: game.id)
    }
    static func file(for game: GameRecord) -> URL {
        Storage.root.appendingPathComponent("ROMs").appendingPathComponent(game.fileName)
    }
    /// The menu at a moment (the upper screen's clock).
    func state(at date: Date) -> ConsoleHomeState {
        var state = self.state
        state.minute = Int(date.timeIntervalSince1970 / 60)
        return state
    }

    // MARK: The keys and the touch screen

    /// A key from the console or a controller (DemoSession.menuInput): the
    /// program has the console while it runs.
    @discardableResult func handle(_ key: PadButton, down: Bool) -> Bool {
        guard down else { return true }
        if let dialog {
            switch key {
            case .left, .right, .up, .down:
                guard dialog.cancel != nil else { break }
                dialogFocus = dialogFocus == "dialog.confirm" ? "dialog.cancel" : "dialog.confirm"
                ConsoleSounds.shared.play(.move)
            case .a:
                self.dialog = nil
                if dialogFocus == "dialog.confirm" || dialog.cancel == nil { dialog.action() } else { ConsoleSounds.shared.play(.back) }
            case .b:
                self.dialog = nil
                ConsoleSounds.shared.play(.back)
                if dialog.cancel == nil { dialog.action() }
            default: break
            }
            return true
        }
        switch key {
        case .up: move(.up)
        case .down: move(.down)
        case .left: move(.left)
        case .right: move(.right)
        case .a: confirm()
        case .b: back()
        default: break
        }
        return true
    }
    /// A touch on the touch screen, at a point of its picture (400 × 300).
    func tap(_ point: CGPoint) {
        guard dialog == nil, let hit = ConsoleHomeLayout.hit(point, state: state) else { return }
        switch hit {
        case .tile(let item):
            if selection == item, shortcut == nil { confirm() } else { choose(item) }
        case .bar(let action):
            perform(action)
        case .setup:
            start(.setup)
        case .shortcut(let item):
            // The small icons open at the first touch, as small buttons do.
            pick(item)
            confirm()
        case .page(let page):
            turn(to: page)
        }
    }
    func choose(_ item: ConsoleHomeItem) {
        guard !opened else { return }
        selection = item
        shortcut = nil
        leaveChosen = false
        page = ConsoleHomeLayout.page(of: item, onHandheld: true)
        ConsoleHomeCursor.selection = item
        ConsoleHaptics.shared.play(.smallButton, .press)
        ConsoleSounds.shared.play(.move)
    }
    /// Round 32: a swipe over the tiles (left: the next page) or a touch on
    /// a page dot; the cursor lands on the same place of the new page.
    func flip(_ delta: Int) { turn(to: page + delta) }
    func turn(to next: Int) {
        guard !opened, dialog == nil else { return }
        let pages = ConsoleHomeLayout.pageCount(onHandheld: true)
        let target = max(0, min(pages - 1, next))
        guard target != page else { ConsoleHaptics.shared.play(.sliderStop, .press); return }
        page = target
        shortcut = nil
        selection = ConsoleHomeLayout.landing(on: target, from: selection, onHandheld: true)
        ConsoleHomeCursor.selection = selection
        ConsoleHaptics.shared.play(.smallButton, .press)
        ConsoleSounds.shared.play(.move)
        NSLog("[home] page %d", page + 1)
    }
    /// One of the small icons chosen (the D-pad up into their row).
    private func pick(_ item: ConsoleHomeShortcut) {
        guard !opened else { return }
        if shortcut != item { ConsoleSounds.shared.play(.move) }
        shortcut = item
        selection = nil
        leaveChosen = false
        ConsoleHaptics.shared.play(.smallButton, .press)
    }
    private func move(_ direction: ConsoleDirection) {
        guard !opened, ConsoleSettings.shared.setupDone else { return }
        if bigCursor, suspended != nil { bigMove(direction); return }
        if let current = shortcut, let index = shortcuts.firstIndex(of: current) {
            switch direction {
            case .left: pick(shortcuts[max(0, index - 1)])
            case .right: pick(shortcuts[min(shortcuts.count - 1, index + 1)])
            case .down:
                // Down onto the nearest tile of the first row under it.
                let x = ConsoleHomeLayout.shortcut(index, of: shortcuts.count).midX
                let firstRow = ConsoleHomeLayout.items(onHandheld: true, page: page).prefix(ConsoleHomeLayout.columns)
                let below = firstRow.min { abs(ConsoleHomeLayout.tile($0, onHandheld: true, shortcuts: true).midX - x) < abs(ConsoleHomeLayout.tile($1, onHandheld: true, shortcuts: true).midX - x) } ?? .card
                choose(below)
            case .up: break
            }
            return
        }
        if direction == .up, !shortcuts.isEmpty, let item = selection,
           let index = ConsoleHomeLayout.items(onHandheld: true, page: page).firstIndex(of: item), index < ConsoleHomeLayout.columns {
            // From the first row up into the small icons, the nearest one.
            let x = ConsoleHomeLayout.tile(item, onHandheld: true, shortcuts: true).midX
            let nearest = shortcuts.indices.min { abs(ConsoleHomeLayout.shortcut($0, of: shortcuts.count).midX - x) < abs(ConsoleHomeLayout.shortcut($1, of: shortcuts.count).midX - x) } ?? 0
            pick(shortcuts[nearest])
            return
        }
        choose(ConsoleHomeLayout.move(from: selection, direction, onHandheld: true))
    }
    /// 放大's HOME (BigHomePanel): the D-pad by what is drawn there — the
    /// row of shortcuts along the top, the programs four by two under it
    /// (the card is not among them: it is the picture), and the two
    /// buttons along the foot (left: 关闭软件 / 返回游戏库; right: 继续,
    /// which the card chosen stands for, as on the small HOME's bar).
    private func bigMove(_ direction: ConsoleDirection) {
        let tiles = BigHomePanel.tiles
        let columns = BigHomePanel.columns
        let rows = max(1, (tiles.count + columns - 1) / columns)
        // The shortcuts' row: up to five across (BigHomePanel.quickRow).
        let across = max(1, min(5, shortcuts.count))
        func shortcutColumn(_ index: Int) -> Int { min(columns - 1, Int((Double(min(index, across - 1)) + 0.5) / Double(across) * Double(columns))) }
        func shortcutAbove(_ column: Int) -> Int { min(shortcuts.count - 1, min(across - 1, Int((Double(column) + 0.5) / Double(columns) * Double(across)))) }
        func tile(row: Int, column: Int) -> ConsoleHomeItem? {
            let index = row * columns + column
            return tiles.indices.contains(index) ? tiles[index] : tiles.last
        }
        func chooseButton(left: Bool) {
            if selection != .card || shortcut != nil || leaveChosen != left { ConsoleSounds.shared.play(.move) }
            selection = .card
            shortcut = nil
            leaveChosen = left
            ConsoleHomeCursor.selection = .card
            ConsoleHaptics.shared.play(.smallButton, .press)
        }
        if let current = shortcut, let index = shortcuts.firstIndex(of: current) {
            switch direction {
            case .left: pick(shortcuts[max(0, index - 1)])
            case .right: pick(shortcuts[min(shortcuts.count - 1, index + 1)])
            case .down: if let below = tile(row: 0, column: shortcutColumn(index)) { choose(below) } else { chooseButton(left: false) }
            case .up: break
            }
            return
        }
        guard let item = selection else { chooseButton(left: false); return }
        if item == .card {
            // One of the two buttons along the foot.
            switch direction {
            case .left: chooseButton(left: true)
            case .right: chooseButton(left: false)
            case .up:
                // Back up where it came down from, if that is over this
                // button; else the column nearest it.
                let half = columns / 2
                let side = leaveChosen ? 0..<half : half..<columns
                let column = bigColumn.flatMap { side.contains($0) ? $0 : nil } ?? (leaveChosen ? half - 1 : half)
                if let above = tile(row: rows - 1, column: column) { choose(above) }
            case .down: break
            }
            return
        }
        guard let index = tiles.firstIndex(of: item) else { chooseButton(left: false); return }
        let row = index / columns, column = index % columns
        switch direction {
        case .left: if column > 0 { choose(tiles[index - 1]) }
        case .right: if column < columns - 1, index + 1 < tiles.count { choose(tiles[index + 1]) }
        case .up:
            if row > 0 { choose(tiles[index - columns]) } else if !shortcuts.isEmpty { pick(shortcuts[shortcutAbove(column)]) }
        case .down:
            if index + columns < tiles.count { choose(tiles[index + columns]) }
            else if row < rows - 1, let last = tiles.last { choose(last) }
            else { bigColumn = column; chooseButton(left: column < columns / 2) }
        }
    }
    /// A, or a second tap on what is chosen: its first way in.
    func confirm() {
        guard !opened else { return }
        if !ConsoleSettings.shared.setupDone { start(.setup); return }
        if let shortcut { start(.shortcut(shortcut)); return }
        guard selection != nil else { choose(.card); return }
        // 放大's HOME, its left button under the cursor.
        if bigCursor, leaveChosen, selection == .card, let left = state.bar.left { perform(left); return }
        if let action = state.bar.right {
            perform(action)
        } else {
            ConsoleHaptics.shared.play(.sliderStop, .press)
        }
    }
    /// B: the cursor goes.
    private func back() {
        guard !opened, selection != nil || shortcut != nil else { return }
        selection = nil
        shortcut = nil
        leaveChosen = false
        ConsoleHomeCursor.selection = nil
        ConsoleSounds.shared.play(.back)
    }
    func perform(_ action: ConsoleHomeAction) {
        guard !opened, let item = selection else { return }
        guard ConsoleSettings.shared.setupDone else { start(.setup); return }
        if item == .card, state.bar.right == nil { ConsoleHaptics.shared.play(.sliderStop, .press); return }
        start(.item(item, action))
    }
    // 12-02 放大's HOME (BigHomePanel), touched: what is touched opens at
    // the first touch, as a button does.
    /// A program's tile.
    func openTile(_ item: ConsoleHomeItem) {
        guard !opened, dialog == nil else { return }
        selection = item
        shortcut = nil
        leaveChosen = false
        page = ConsoleHomeLayout.page(of: item, onHandheld: true)
        ConsoleHomeCursor.selection = item
        confirm()
    }
    /// One of the row of shortcuts.
    func openShortcut(_ item: ConsoleHomeShortcut) {
        guard !opened, dialog == nil, shortcuts.contains(item) else { return }
        pick(item)
        confirm()
    }
    /// Its two buttons: the software that waits, continued or closed (closing asks first).
    func actOnSuspended(_ action: ConsoleHomeAction) {
        guard !opened, dialog == nil, suspended != nil else { return }
        selection = .card
        shortcut = nil
        // (The cursor stays on the button touched: 关闭软件's question cancelled, it is there.)
        leaveChosen = action.isQuiet
        page = 0
        ConsoleHomeCursor.selection = .card
        perform(action)
    }
    private func start(_ request: ConsoleHomeRequest) {
        guard !opened else { return }
        opened = true
        ConsoleHaptics.shared.play(.smallButton, .press)
        switch request {
        case .item(.card, .continueGame), .item(.card, .continueDemo), .item(.card, .closeGame), .item(.card, .closeDemo): break
        case .item(.card, _), .item(.camera, _), .item(.album, _), .item(.settings, _), .item(.activity, _), .item(.theme, _), .item(.manual, _), .item(.modes, _), .item(.pictureFrame, _), .item(.tinBox, _), .setup:
            ConsoleSounds.shared.play(.launch)
        default: ConsoleSounds.shared.play(.select)
        }
        NSLog("[home] open %@", String(describing: request))
        open(request)
    }
    /// A question before something that cannot be undone; 取消 (or B) leaves
    /// the menu as it was.
    func ask(_ dialog: ConsoleHomeDialog) {
        opened = false
        dialogFocus = dialog.cancel == nil ? "dialog.confirm" : "dialog.cancel"
        self.dialog = dialog
    }
    /// The dialog put away without its button (a touch beside it): a
    /// question is not answered; a notice has been read.
    func dismissDialog() {
        guard let dialog else { return }
        self.dialog = nil
        if dialog.cancel == nil { dialog.action() }
    }
}

// MARK: - The two screens

/// The upper LCD: the clock, the battery and what is chosen. With software
/// suspended under the menu and its tile chosen (round 30), the software as
/// it was left (`suspendedTop`: its picture, its name, the key prompts).
struct ConsoleHomeProgramTop: View {
    @ObservedObject var model: ConsoleHomeProgram
    var suspendedTop: AnyView? = nil
    @ObservedObject private var battery = BatteryLight.shared
    var body: some View {
        if let suspendedTop, model.suspended != nil, model.shortcut == nil, model.selection == .card || model.selection == nil {
            suspendedTop
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("home-top")
        } else {
            menuTop
        }
    }
    private var menuTop: some View {
        GeometryReader { proxy in
            let s = min(proxy.size.width / 500, proxy.size.height / 300)
            // The clock turns over with the minute (a timer kept in the view
            // was made anew with every redraw).
            TimelineView(.everyMinute) { context in
                ConsoleHomeTopArt(state: model.state(at: context.date))
                    .frame(width: 500, height: 300)
                    .scaleEffect(s, anchor: .topLeading)
                    .frame(width: 500 * s, height: 300 * s, alignment: .topLeading)
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .background(SystemMenuStyle.status)
            }
        }
        .clipped()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home-top")
    }
}

/// The touch screen: the tiles and the bar, touched where they are drawn.
/// Each tile and button also has an element of its own for assistive access
/// and the UI tests, named as on the console in the library ("主菜单：相机",
/// "开启").
struct ConsoleHomeProgramBottom: View {
    @ObservedObject var model: ConsoleHomeProgram
    /// An iPad's pointer (a trackpad, a mouse) over the picture, in its points: a light plate under
    /// the tile, small icon or button it rests on (they are drawn in the picture, where the system's
    /// hover effect cannot reach). Nil with no pointer, and on a phone.
    @State private var pointer: CGPoint?
    var body: some View {
        GeometryReader { proxy in
            let s = min(proxy.size.width / 400, proxy.size.height / 300)
            let origin = CGPoint(x: (proxy.size.width - 400 * s) / 2, y: (proxy.size.height - 300 * s) / 2)
            let state = model.state
            ZStack(alignment: .topLeading) {
                SystemMenuBackdrop()
                ConsoleHomeBottomArt(state: state)
                    .frame(width: 400, height: 300)
                    .scaleEffect(s, anchor: .topLeading)
                    .frame(width: 400 * s, height: 300 * s, alignment: .topLeading)
                    .offset(x: origin.x, y: origin.y)
                    .accessibilityHidden(true)
                if let rect = hovered(state: state) {
                    RoundedRectangle(cornerRadius: 12 * s, style: .continuous)
                        .fill(SystemMenuStyle.ink.opacity(0.07))
                        .frame(width: rect.width * s, height: rect.height * s)
                        .position(x: origin.x + rect.midX * s, y: origin.y + rect.midY * s)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                Color.clear.contentShape(Rectangle())
                    .onTapGesture { location in
                        model.tap(CGPoint(x: (location.x - origin.x) / s, y: (location.y - origin.y) / s))
                    }
                    .onContinuousHover { phase in
                        guard PadLayoutGate.isPad else { return }
                        switch phase {
                        case .active(let location): pointer = CGPoint(x: (location.x - origin.x) / s, y: (location.y - origin.y) / s)
                        case .ended: pointer = nil
                        }
                    }
                    // Round 32: a swipe sideways turns the page of tiles.
                    .gesture(DragGesture(minimumDistance: 12).onEnded { value in
                        let dx = value.translation.width, dy = value.translation.height
                        guard abs(dx) > abs(dy), abs(dx) > 36 * s else { return }
                        model.flip(dx < 0 ? 1 : -1)
                    })
                markers(state: state, s: s, origin: origin)
                // PS-08: over the foot of the tiles, the bar's 继续 left clear.
                if let undo = model.undo {
                    ConsoleHomeUndoBar(undo: undo, s: max(0.6, min(1.2, s)))
                        .frame(maxWidth: 384 * s)
                        .position(x: origin.x + 200 * s, y: origin.y + 226 * s)
                }
                if let dialog = model.dialog, !model.dialogOverDisplay {
                    ConsoleHomeDialogView(model: model, dialog: dialog, s: max(0.55, min(1.2, s)))
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .clipped()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home-bottom")
    }
    /// What the pointer rests on, in the picture's points (ConsoleHomeLayout.hit): a tile, one of
    /// the small icons, one of the bar's buttons.
    private func hovered(state: ConsoleHomeState) -> CGRect? {
        guard let pointer, let hit = ConsoleHomeLayout.hit(pointer, state: state) else { return nil }
        let row = state.shortcuts
        switch hit {
        case .tile(let item): return ConsoleHomeLayout.tile(item, onHandheld: state.onHandheld, shortcuts: !row.isEmpty)
        case .shortcut(let shortcut): return row.firstIndex(of: shortcut).map { ConsoleHomeLayout.shortcut($0, of: row.count) }
        case .bar(let action): return state.bar.left == action ? ConsoleHomeLayout.leftButton : ConsoleHomeLayout.rightButton
        default: return nil
        }
    }
    @ViewBuilder private func markers(state: ConsoleHomeState, s: Double, origin: CGPoint) -> some View {
        if state.setupPending {
            let button = ConsoleHomeLayout.setupButton
            marker(String(localized: "主菜单：开始设置"), rect: button, s: s, origin: origin)
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { model.tap(CGPoint(x: button.midX, y: button.midY)) }
        } else {
            ForEach(Array(state.shortcuts.enumerated()), id: \.element) { index, shortcut in
                let rect = ConsoleHomeLayout.shortcut(index, of: state.shortcuts.count)
                marker(shortcut.title, rect: rect, s: s, origin: origin)
                    .accessibilityValue(shortcut == .keyTaps ? (state.keyTaps ? String(localized: "开") : String(localized: "关")) : shortcut == .speed ? (state.speedLocked ? String(localized: "典藏卡带") : "\(Int(state.speed))×") : shortcut == .slots ? "\(state.slot)" : shortcut.blurb)
                    .accessibilityAddTraits(state.shortcut == shortcut ? [.isButton, .isSelected] : .isButton)
                    .accessibilityAction { model.tap(CGPoint(x: rect.midX, y: rect.midY)) }
            }
            ForEach(ConsoleHomeLayout.items(onHandheld: true, page: state.page)) { item in
                let rect = ConsoleHomeLayout.tile(item, onHandheld: true, shortcuts: !state.shortcuts.isEmpty)
                marker(String(localized: "主菜单：\(item.title)"), rect: rect, s: s, origin: origin)
                    .accessibilityValue(item == .card ? (state.card?.title ?? (state.looseTitle == nil ? String(localized: "没有卡带") : String(localized: "没插到底"))) : item.blurb)
                    .accessibilityAddTraits(state.selection == item ? [.isButton, .isSelected] : .isButton)
                    .accessibilityAction { model.tap(CGPoint(x: rect.midX, y: rect.midY)) }
            }
            // Round 32: the other pages, by their dots.
            let pages = state.pageCount
            if pages > 1 {
                ForEach(0..<pages, id: \.self) { page in
                    if page != state.page {
                        marker(String(localized: "主菜单：第 \(page + 1) 页"), rect: ConsoleHomeLayout.pageDot(page, of: pages).insetBy(dx: -4, dy: -5), s: s, origin: origin)
                            .accessibilityAddTraits(.isButton)
                            .accessibilityAction { model.turn(to: page) }
                    }
                }
            }
            let bar = state.bar
            if let left = bar.left {
                let rect = ConsoleHomeLayout.leftButton
                marker(left.title, rect: rect, s: s, origin: origin)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { model.perform(left) }
            }
            if let right = bar.right {
                let rect = ConsoleHomeLayout.rightButton
                marker(right.title, rect: rect, s: s, origin: origin)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { model.perform(right) }
            }
        }
    }
    private func marker(_ label: String, rect: CGRect, s: Double, origin: CGPoint) -> some View {
        Rectangle().fill(Color.white.opacity(0.001))
            .frame(width: rect.width * s, height: rect.height * s)
            .position(x: origin.x + rect.midX * s, y: origin.y + rect.midY * s)
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel(label)
    }
}

/// On a phone (its LCDs too small to read the menu in), the two screens over
/// the whole display, one above the other; the console's HOME key is under
/// them, so a button below says 返回游戏库.
struct ConsoleHomeProgramFullScreen: View {
    @ObservedObject var model: ConsoleHomeProgram
    var suspendedTop: AnyView? = nil
    /// Round 33: in one of the looks the bands round the two screens are its
    /// paper, a hairline between them, and 返回游戏库 the look's button.
    @ScreenStyle private var style
    private var band: Color { style.isDrawn ? SystemMenuStyle.paper : SystemMenuStyle.bar }
    var body: some View {
        GeometryReader { proxy in
            let insets = proxy.safeAreaInsets
            let topHeight = min(proxy.size.height * 0.42, proxy.size.width * 0.6)
            // With software suspended (round 30) the bar's 继续 is the way
            // back: no button of its own below.
            let leaveButton = model.suspended == nil
            VStack(spacing: 0) {
                ConsoleHomeProgramTop(model: model, suspendedTop: suspendedTop)
                    .frame(width: proxy.size.width, height: topHeight)
                    .padding(.top, insets.top)
                    .background(style.isDrawn ? SystemMenuStyle.paper : SystemMenuStyle.status)
                if style.isDrawn { MenuHairline(style: style) } else { Rectangle().fill(SystemMenuStyle.bar).frame(height: 4) }
                // (The rest of the display: a height worked out from the safe
                // area's size left the display's foot uncovered.)
                ConsoleHomeProgramBottom(model: model)
                    .frame(minHeight: 120, maxHeight: .infinity)
                    .background(band)
                if leaveButton {
                    Button {
                        ConsoleSounds.shared.play(.back)
                        model.leave()
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: "house").font(.system(size: 13, weight: .bold))
                            Text("返回游戏库").font(.system(size: 14, weight: .bold, design: .rounded))
                        }
                        .foregroundStyle(style.isDrawn ? StyleMenuButtonFace.ink(style, primary: false) : Color.white)
                        .padding(.horizontal, 18).frame(height: 40)
                        .background {
                            if style.isDrawn { StyleMenuButtonFace(style: style, primary: false) } else { Capsule().fill(.white.opacity(0.14)) }
                        }
                        .contentShape(Capsule())
                    }
                    .buttonStyle(MenuPressStyle())
                    .accessibilityIdentifier("home-leave")
                    .frame(maxWidth: .infinity, minHeight: 58)
                    .padding(.bottom, insets.bottom)
                    .background(band)
                } else {
                    band.frame(height: insets.bottom + 4)
                }
            }
            .ignoresSafeArea()
        }
    }
}

/// The menu's question over the touch screen (round 30): 取消 on the left,
/// what it does on the right, the cursor on 取消 first.
struct ConsoleHomeDialogView: View {
    @ObservedObject var model: ConsoleHomeProgram
    var dialog: ConsoleHomeDialog
    var s: Double
    /// Over the whole display (the question asked over it where the LCDs
    /// are too small): the shade reaches the display's edges, past the safe
    /// area (the cover's camera column, its foot); the card stays inside it.
    var wholeDisplay = false
    var body: some View {
        ZStack {
            Color.black.opacity(0.45).onTapGesture { model.dismissDialog() }.accessibilityHidden(true)
                .ignoresSafeArea(edges: wholeDisplay ? .all : [])
            VStack(alignment: .leading, spacing: 8 * s) {
                Text(dialog.title).font(.system(size: AppMetrics.text(13, s), weight: .bold, design: .rounded))
                Text(dialog.message).font(.system(size: AppMetrics.text(10, s))).foregroundStyle(SystemMenuStyle.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                // Two buttons a finger high, apart enough not to take one for the other.
                HStack(spacing: max(12, 8 * s)) {
                    if let cancel = dialog.cancel {
                        button(cancel, id: "dialog.cancel", color: SystemMenuStyle.inkSoft, identifier: "close-cancel") {
                            model.dialog = nil
                            ConsoleSounds.shared.play(.back)
                        }
                    }
                    // A notice's one button is the menu's blue, not 关闭's red.
                    button(dialog.confirm, id: "dialog.confirm", color: dialog.cancel == nil ? SystemMenuStyle.accent : SystemMenuStyle.stop,
                           identifier: dialog.cancel == nil ? "dialog-ok" : "close-confirm") {
                        let action = dialog.action
                        model.dialog = nil
                        action()
                    }
                }
            }
            .padding(14 * s).frame(maxWidth: 280 * s, alignment: .leading)
            .background(SystemMenuStyle.paper, in: RoundedRectangle(cornerRadius: 12 * s, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12 * s, style: .continuous).strokeBorder(SystemMenuStyle.tileEdge, lineWidth: 1))
            .foregroundStyle(SystemMenuStyle.ink)
            .padding(16 * s)
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
        }
        .environment(\.colorScheme, .light)
    }
    private func button(_ title: String, id: String, color: Color, identifier: String, action: @escaping () -> Void) -> some View {
        Button { model.dialogFocus = id; action() } label: {
            Text(title).font(.system(size: AppMetrics.text(11, s), weight: .bold, design: .rounded)).foregroundStyle(.white)
                .frame(maxWidth: .infinity).frame(height: max(AppMetrics.touch, 30 * s))
                .background(color, in: Capsule())
                .overlay { if model.dialogFocus == id { MenuCursorRing(shape: Capsule(), s: s, color: .white) } }
        }
        .buttonStyle(MenuPressStyle())
        .accessibilityLabel(title)
        .accessibilityIdentifier(identifier)
    }
}

/// PS-08: what a small icon just did, and 撤销 for five seconds — drawn as
/// the library's bar for a card deleted (LibraryView.cutUndoBar), in the
/// menu's ink.
struct ConsoleHomeUndoBar: View {
    var undo: ConsoleHomeUndo
    var s: Double
    var body: some View {
        HStack(spacing: 12 * s) {
            Image(systemName: undo.symbol).font(.system(size: AppMetrics.text(13, s), weight: .bold))
                .accessibilityHidden(true)
            Text(undo.text).font(.system(size: AppMetrics.text(13, s), weight: .semibold)).lineLimit(1).minimumScaleFactor(0.75)
            Button { undo.undo() } label: {
                Text("撤销").font(.system(size: AppMetrics.text(13, s), weight: .heavy))
                    .padding(.horizontal, 10 * s).padding(.vertical, 5 * s)
                    .background(Capsule().fill(SystemMenuStyle.accent.opacity(0.18)))
                    .padding(.vertical, 4 * s)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("home-undo")
        }
        .foregroundStyle(SystemMenuStyle.ink)
        .padding(.leading, 14 * s).padding(.trailing, 8 * s).padding(.vertical, 3 * s)
        .background(Capsule().fill(.regularMaterial))
        .fixedSize(horizontal: false, vertical: true)
        .transition(.opacity.combined(with: .move(edge: .bottom)))
        .environment(\.colorScheme, .light)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home-undo-bar")
    }
}

// MARK: - 放大's HOME (12-02)

/// 12-02: HOME out of the small screens, over the whole display, where the
/// way of holding is 放大 (BigHomeLayout): the software that waits at the
/// top — its upper screen, dimmed a little, marked 已暂停, and its name —
/// the row of shortcuts, the programs four by two, and its two buttons
/// along the foot (关闭软件 or 返回游戏库, and 继续). Touched, everything
/// opens at the first touch, as buttons do; the console's keys and a
/// controller move the same cursor as on the small screens.
struct BigHomePanel: View {
    /// The programs it shows, four by two (the software is the picture at
    /// the top, not a tile); the cursor moves over them as drawn
    /// (ConsoleHomeProgram.bigMove).
    static var tiles: [ConsoleHomeItem] { ConsoleHomeLayout.items(onHandheld: true).filter { $0 != .card } }
    static let columns = 4
    @ObservedObject var model: ConsoleHomeProgram
    var ctx: HomeMenuContext
    var pose: BigScreens
    /// The iPhone Duo open: its crease and safe area in the handheld's frame.
    var fold: CGRect? = nil
    var insets: EdgeInsets? = nil
    var haptics: Bool
    @ScreenStyle private var style
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        GeometryReader { safeProxy in
            GeometryReader { proxy in
                let layout = homeLayout(size: proxy.size, safe: insets ?? safeProxy.safeAreaInsets, cameras: DeviceFoldRegions.occlusions(proxy))
                let state = model.state
                ZStack(alignment: .topLeading) {
                    SystemMenuBackdrop()
                    picture(layout)
                    sliders(layout)
                    titleRow(layout)
                    if style.isDrawn {
                        MenuHairline(style: style).frame(width: layout.quick.width).position(x: layout.quick.midX, y: layout.quick.minY - 7)
                    }
                    quickRow(layout, state: state)
                    grid(layout, state: state)
                    buttons(layout, state: state)
                    if let undo = model.undo {
                        ConsoleHomeUndoBar(undo: undo, s: 1)
                            .frame(maxWidth: layout.buttons.width)
                            .position(x: layout.buttons.midX, y: layout.buttons.minY - 30)
                    }
                    if let dialog = model.dialog, !model.dialogOverDisplay {
                        ConsoleHomeDialogView(model: model, dialog: dialog, s: 1.25)
                            .frame(width: proxy.size.width, height: proxy.size.height)
                    }
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
            }
            .ignoresSafeArea()
        }
        .environment(\.colorScheme, .light)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("big-home")
    }
    private func homeLayout(size: CGSize, safe: EdgeInsets, cameras: [CGRect]) -> BigHomeLayout {
        switch pose {
        case .duoHand:
            return BigHomeLayout.duoHand(size: size, fold: fold ?? CGRect(x: 0, y: size.height / 2, width: size.width, height: 0),
                                         top: safe.top, bottom: safe.bottom)
        case .cover:
            return BigHomeLayout.cover(size: size, bottom: safe.bottom, cameras: cameras)
        case .phone:
            return BigHomeLayout.phone(size: size, top: safe.top, bottom: safe.bottom, displayScale: displayScale)
        }
    }
    /// The waiting software's upper screen, live, a little dimmed; what it
    /// last said in a corner of it.
    private func picture(_ l: BigHomeLayout) -> some View {
        let r = l.picture
        let inset: Double = l.framed ? 14 : 10
        return Group {
            if l.framed {
                LCDFrame { screen }
            } else {
                screen.clipped()
            }
        }
        .accessibilityHidden(true)
        .frame(width: r.width, height: r.height)
        .overlay(alignment: .bottomTrailing) { pausedTag.padding(inset).accessibilityHidden(true) }
        // 保存进度, 读取进度 and the rest answer here, as on the small
        // HOME's upper screen (its status line).
        .overlay(alignment: .bottomLeading) {
            statusTag.frame(maxWidth: r.width * 0.62, alignment: .leading).padding(inset)
        }
        .position(x: r.midX, y: r.midY)
    }
    @ViewBuilder private var statusTag: some View {
        if !ctx.status.isEmpty {
            Text(ctx.status).font(.system(size: 11.5, design: .monospaced)).lineLimit(2)
                .foregroundStyle(statusInk)
                .padding(.horizontal, 9).padding(.vertical, 4)
                .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(statusGround))
        }
    }
    private var statusInk: Color {
        switch style {
        case .pencil: return StylePaint.graphite
        case .glass: return StylePaint.navy
        case .white: return Color.black
        case .retro: return Color.white
        }
    }
    private var statusGround: Color {
        style == .retro ? Color.black.opacity(0.62) : Color.white.opacity(0.9)
    }
    private var screen: some View {
        ctx.screen
            .overlay(Color.black.opacity(0.16))
            .allowsHitTesting(false)
    }
    @ViewBuilder private var pausedTag: some View {
        let label = Text("已暂停").font(.system(size: 12.5, weight: .bold))
        switch style {
        case .pencil:
            label.foregroundStyle(StylePaint.graphite).padding(.horizontal, 10).padding(.vertical, 4)
                .background { PencilMarker() }
        case .glass:
            label.foregroundStyle(StylePaint.navy).padding(.horizontal, 10).padding(.vertical, 4)
                .background(Capsule().fill(Color.white.opacity(0.92)))
        case .white:
            label.foregroundStyle(Color.white).padding(.horizontal, 10).padding(.vertical, 4)
                .background(Capsule().fill(Color.black))
        case .retro:
            label.foregroundStyle(Color.white).padding(.horizontal, 10).padding(.vertical, 4)
                .background(Capsule().fill(Color.black.opacity(0.7)))
        }
    }
    /// The volume and the 3D slider beside the picture where there is room
    /// (the Duo open: 放大's keys have none).
    @ViewBuilder private func sliders(_ l: BigHomeLayout) -> some View {
        if let v = l.volume {
            VolumeSlider(ink: SystemMenuStyle.ink, haptics: haptics)
                .scaleEffect(0.82).position(x: v.midX, y: v.midY)
        }
        if let d = l.depth {
            DepthSlider(depth: ctx.depth, ink: SystemMenuStyle.ink, haptics: haptics)
                .scaleEffect(0.82).position(x: d.midX, y: d.midY)
        }
    }
    private func titleRow(_ l: BigHomeLayout) -> some View {
        HStack(spacing: 8) {
            Group {
                if let icon = ctx.icon {
                    Image(decorative: icon, scale: 1).resizable().interpolation(.high)
                } else if ctx.isDemo {
                    SplashMark().background(Palette.panel)
                } else {
                    Image(systemName: "gamecontroller.fill").font(.system(size: 13)).foregroundStyle(.white)
                        .frame(maxWidth: .infinity, maxHeight: .infinity).background(SystemMenuStyle.inkSoft)
                }
            }
            .frame(width: 26, height: 26)
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .accessibilityHidden(true)
            Text(ctx.title).font(.system(size: pose == .cover ? 15 : 17, weight: .bold))
                .foregroundStyle(SystemMenuStyle.ink).lineLimit(1).minimumScaleFactor(0.7)
            Spacer(minLength: 8)
            Text(ctx.isDemo ? String(localized: "原创演示 · 内置") : (ctx.publisher ?? ""))
                .font(.system(size: 12.5)).foregroundStyle(SystemMenuStyle.inkSoft).lineLimit(1)
        }
        .frame(width: l.title.width, height: l.title.height)
        .position(x: l.title.midX, y: l.title.midY)
        .accessibilityElement(children: .combine)
    }
    /// The shortcuts in one row: five across, the rest a swipe away.
    private func quickRow(_ l: BigHomeLayout, state: ConsoleHomeState) -> some View {
        let count = max(1, min(5, state.shortcuts.count))
        let gap = 8.0
        let each = (Double(l.quick.width) - gap * Double(count - 1)) / Double(count)
        let s = pose == .cover ? 1.3 : 1.45
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: gap) {
                ForEach(state.shortcuts) { shortcut in
                    Button { model.openShortcut(shortcut) } label: {
                        ConsoleHomeShortcutArt(shortcut: shortcut, selected: state.shortcut == shortcut, state: state)
                            .frame(width: each / s, height: Double(l.quick.height) / s)
                            .scaleEffect(s)
                            .frame(width: each, height: l.quick.height)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(MenuPressStyle())
                    .accessibilityLabel(shortcut.title)
                    .accessibilityValue(shortcutValue(shortcut, state: state))
                    // (The cursor on it, as on the small HOME's markers.)
                    .accessibilityAddTraits(state.shortcut == shortcut ? .isSelected : [])
                }
            }
            .frame(minWidth: l.quick.width)
        }
        .scrollDisabled(state.shortcuts.count <= 5)
        .frame(width: l.quick.width, height: l.quick.height)
        .position(x: l.quick.midX, y: l.quick.midY)
    }
    private func shortcutValue(_ shortcut: ConsoleHomeShortcut, state: ConsoleHomeState) -> String {
        switch shortcut {
        case .keyTaps: return state.keyTaps ? String(localized: "开") : String(localized: "关")
        case .speed: return state.speedLocked ? String(localized: "典藏卡带") : "\(Int(state.speed))×"
        case .slots: return "\(state.slot)"
        default: return shortcut.blurb
        }
    }
    /// The programs, four by two (the software is the picture at the top, not a tile).
    private func grid(_ l: BigHomeLayout, state: ConsoleHomeState) -> some View {
        let items = Self.tiles
        let columns = Self.columns
        let rows = max(1, (items.count + columns - 1) / columns)
        let cell = CGSize(width: l.grid.width / CGFloat(columns), height: l.grid.height / CGFloat(rows))
        let s = min(Double(cell.width) / Double(ConsoleHomeLayout.tileSize.width), Double(cell.height) / Double(ConsoleHomeLayout.tileSize.height), 1.35)
        return ZStack(alignment: .topLeading) {
            ForEach(Array(items.enumerated()), id: \.element) { index, item in
                Button { model.openTile(item) } label: {
                    ConsoleHomeTileArt(item: item, state: state)
                        .scaleEffect(s)
                        .frame(width: cell.width, height: cell.height)
                        .contentShape(Rectangle())
                }
                .buttonStyle(MenuPressStyle())
                .accessibilityLabel(String(localized: "主菜单：\(item.title)"))
                .accessibilityValue(item.blurb)
                .accessibilityAddTraits(state.selection == item ? .isSelected : [])
                .position(x: l.grid.minX + cell.width * (CGFloat(index % columns) + 0.5), y: l.grid.minY + cell.height * (CGFloat(index / columns) + 0.5))
            }
        }
    }
    /// 关闭软件 (or the demo's 返回游戏库) and 继续, the way back the main one.
    private func buttons(_ l: BigHomeLayout, state: ConsoleHomeState) -> some View {
        let demo = model.suspended?.isDemo ?? false
        let leave: ConsoleHomeAction = demo ? .closeDemo : .closeGame
        let go: ConsoleHomeAction = demo ? .continueDemo : .continueGame
        let gap = 14.0
        let each = (Double(l.buttons.width) - gap) / 2
        return HStack(spacing: gap) {
            // (The cursor on either: the card chosen, and which of the two.)
            let onCard = state.selection == .card && state.shortcut == nil
            actionButton(leave, width: each, height: l.buttons.height, focused: onCard && model.leaveChosen)
            actionButton(go, width: each, height: l.buttons.height, focused: onCard && !model.leaveChosen)
        }
        .position(x: l.buttons.midX, y: l.buttons.midY)
    }
    private func actionButton(_ action: ConsoleHomeAction, width: Double, height: Double, focused: Bool) -> some View {
        let primary = !action.isQuiet
        let color = action == .closeGame ? SystemMenuStyle.stop : primary ? SystemMenuStyle.go : SystemMenuStyle.inkSoft
        return Button { model.actOnSuspended(action) } label: {
            HStack(spacing: 8) {
                Image(systemName: action.symbol).font(.system(size: 15, weight: .bold))
                Text(action.title).font(.system(size: 17, weight: primary ? .bold : .semibold))
            }
            .foregroundStyle(style.isDrawn ? StyleMenuButtonFace.ink(style, primary: primary, stop: action == .closeGame) : Color.white)
            .frame(width: width, height: height)
            .background {
                if style.isDrawn {
                    StyleMenuButtonFace(style: style, primary: primary)
                } else {
                    Capsule().fill(LinearGradient(colors: [color, color.opacity(0.78)], startPoint: .top, endPoint: .bottom))
                        .overlay(Capsule().strokeBorder(.white.opacity(0.28), lineWidth: 1))
                }
            }
            .overlay { if focused { MenuCursorRing(shape: Capsule(), s: 1.2, color: SystemMenuStyle.accent) } }
            .contentShape(Capsule())
        }
        .buttonStyle(MenuPressStyle())
        .accessibilityLabel(action.title)
        .accessibilityAddTraits(focused ? .isSelected : [])
    }
}

