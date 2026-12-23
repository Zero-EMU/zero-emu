import SwiftUI

// The play modes (round 16). The HOME menu itself is drawn in the console's
// screens since round 17 (SystemMenu.swift, HomeMenuScreens.swift).

/// The ways to play; round 31: four, TV模式 among them, chosen
/// in the menu's 游玩模式. Raw values are stored in UserDefaults
/// (`foldarc.mode`).
enum ScreenLayout: String, CaseIterable, Identifiable {
    /// The iPhone is the handheld: on iPhone Duo the two halves of the drawn
    /// console sit on the two halves of the display, the fold is the hinge.
    case handheld
    /// The whole console lies on the screen; its hinge works: fold the lid,
    /// shut it to sleep.
    case tabletop
    /// The screens with every control enlarged around them (was "大按键",
    /// which lacked START, SELECT and both sticks).
    case controller
    /// Round 31: the TV shows the two screens
    /// (AirPlay or a cable), the iPhone in the hands is the controller —
    /// keys and the touch screen (TVOutput).
    case tv
    /// 11-07: 沉浸模式 — with a controller
    /// connected, the display shows the game's two screens and nothing else
    /// (no casing, no keys); without one it waits in 手柄模式 (PlayView).
    case immersive
    var id: Self { self }
    static let defaultsKey = "foldarc.mode"

    var title: String {
        switch self {
        case .handheld: return String(localized: "掌机模式")
        case .tabletop: return String(localized: "桌面模式")
        case .controller: return String(localized: "手柄模式")
        case .tv: return String(localized: "TV模式")
        case .immersive: return String(localized: "沉浸模式")
        }
    }
    var summary: String {
        switch self {
        case .handheld:
            // (I-32: the Duo open, said so — read on its cover, where there is no crease, it was not true.)
            return DeviceShape.hasHinge ? String(localized: "打开的 iPhone Duo 就是掌机：上下两半对着两块屏，折痕当铰链。")
                                        : PadLayoutGate.says(String(localized: "iPad 就是掌机：两块屏放到最大，按键在两边，拇指够得到的地方。"), else: String(localized: "iPhone 就是掌机：两块屏横着铺满，按键在下面，拇指够得到的地方。"))
        case .tabletop: return String(localized: "整台掌机摆在屏幕上。拖动铰链开合上盖，合上就休眠。")
        // (12-18: one shorter line for the iPhone and the iPad alike: the longer one left its last word on a line of its own)
        case .controller: return String(localized: "画面在上，大按键在下，不用外接手柄。")
        case .tv: return PadLayoutGate.says(String(localized: "电视上放游戏画面（装在你选的电视里），iPad 拿在手里当手柄：按键和下屏都在 iPad 上。"), else: String(localized: "电视上放游戏画面（装在你选的电视里），iPhone 拿在手里当手柄：按键和下屏都在 iPhone 上。"))
        case .immersive: return String(localized: "接上外置手柄，整块屏幕只放游戏的两块屏，没有机身和按键；用手柄玩，手柄的 HOME 打开主菜单。")
        }
    }
    var symbol: String {
        switch self {
        case .handheld: return "iphone"
        case .tabletop: return "laptopcomputer"
        case .controller: return "gamecontroller"
        case .tv: return "tv"
        case .immersive: return "arrow.up.left.and.arrow.down.right"
        }
    }
    /// TV模式 is Zero EMU Pro's; the others are everyone's.
    var isOpen: Bool { self != .tv || ProAccess.isPro }
    /// The mode the user last chose; 掌机模式 the first time. TV模式 kept
    /// from a time with Pro is not used without it (it stays kept, and is
    /// the mode again once Pro is back).
    static var stored: ScreenLayout {
        let kept = UserDefaults.standard.string(forKey: defaultsKey).flatMap(ScreenLayout.init(rawValue:)) ?? .handheld
        return kept.isOpen ? kept : .handheld
    }
}

/// 掌机模式 drawn more than one way, the others listed under its row in
/// 游玩模式. On an iPhone with no hinge (11-26): the console laid out for a
/// phone — both screens across the display, every key a thumb's size under
/// them (PhoneConsoleLayout) — and 经典, as it was before: the whole folding
/// console drawn on the display, its two halves and its hinge, smaller. On an
/// iPad (12-10): its own console (PadPlayLayout); 经典, the folding console as
/// it is drawn over the whole window, as the iPhone Duo's inner display has it;
/// and 整台, that console whole in the middle of the window, its corners
/// showing (PadDrawnConsole). The raw value is stored in UserDefaults
/// (`FoldArc.phone.handheldLook`).
enum PhoneHandheldLook: String, CaseIterable, Identifiable {
    case large
    case classic
    /// An iPad's only.
    case whole
    var id: Self { self }
    static let defaultsKey = "FoldArc.phone.handheldLook"
    /// The one last chosen; the device's own console the first time.
    static var stored: PhoneHandheldLook {
        UserDefaults.standard.string(forKey: defaultsKey).flatMap(PhoneHandheldLook.init(rawValue:)) ?? .large
    }
    /// The ones listed under 掌机模式 on an iPad.
    static let pad: [PhoneHandheldLook] = [.classic, .whole]
    /// Its row in 游玩模式: 掌机模式 itself, and the others under it.
    var title: String {
        switch self {
        case .large: return ScreenLayout.handheld.title
        // (12-16: 经典 is an iPad's name, beside its 整台; an iPhone has no 整台, and 经典 there said nothing of what
        // the row is: 整台翻盖, as 1.1.0 had it)
        case .classic: return PadLayoutGate.says(String(localized: "掌机模式 · 经典"), else: String(localized: "掌机模式 · 整台翻盖"))
        case .whole: return String(localized: "掌机模式 · 整台")
        }
    }
    var summary: String {
        switch self {
        case .large: return ScreenLayout.handheld.summary
        case .classic:
            return PadLayoutGate.says(String(localized: "掌机原来的样子：上下两半铺满屏幕，喇叭、滑杆和按键都画出来，两块屏比「掌机模式」的小。"),
                                      else: String(localized: "一整台折叠掌机画在屏幕上：上下两半和铰链都在，屏和按键小一些。"))
        case .whole: return String(localized: "整台掌机连外壳摆在屏幕中间，屏和按键小一些。")
        }
    }
}
