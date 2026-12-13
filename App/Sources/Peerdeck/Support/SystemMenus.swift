import AppKit
import L10n

/// 主菜单里由系统提供的菜单项（文件、编辑、隐藏、窗口排列…）。
/// SwiftUI 和 AppKit 按进程启动时的语言生成它们，之后不会变；app 内切换语言后由这里把标题换掉。
/// 译文直接取系统框架自己的字符串表，和用新语言重新启动时看到的一样；查不到的（系统以后改名、新加的项）保持原样。
/// 没切换过语言时什么都不做。
@MainActor
enum SystemMenus {
    private static let sources: [(bundle: String, table: String, keys: [String])] = [
        ("com.apple.SwiftUI", "MainMenu", [
            "File", "Edit", "View", "Window", "Help", "%@ Help",
            "Settings…", "Services", "Hide %@", "Hide Others", "Show All", "Quit %@",
            "Close", "Close All", "Undo", "Redo", "Cut", "Copy", "Paste", "Delete", "Select All",
            "Show Toolbar", "Show Sidebar", "Enter Full Screen", "Minimize", "Zoom", "Bring All to Front",
        ]),
        ("com.apple.AppKit", "MenuCommands", [
            "Quit and Keep Windows", "Quit and Close All Windows", "Exit Full Screen", "Hide Sidebar",
            "Minimize All", "Zoom All", "Arrange in Front", "Remove Window from Set",
            "Fill", "Center", "Move & Resize", "Halves", "Quarters_Header", "Quarters_MenuItem", "Arrange",
            "Left", "Right", "Top", "Bottom", "Top Left", "Top Right", "Bottom Left", "Bottom Right",
            "Left & Right", "Right & Left", "Top & Bottom", "Bottom & Top",
            "Left & Quarters", "Right & Quarters", "Top & Quarters", "Bottom & Quarters",
            "Return to Previous Size", "Full Screen Tile", "Left of Screen", "Right of Screen",
        ]),
        ("com.apple.AppKit", "InputManager", ["AutoFill", "Contact…", "Passwords…", "Credit Card…", "Emoji & Symbols"]),
        ("com.apple.AppKit", "DictationManager", ["Start Dictation…"]),
        ("com.apple.AppKit", "Toolbar", ["Hide Toolbar"]),
    ]

    /// 现在的标题（任意一种支持的语言）→ 当前语言的标题
    private static var titles: [String: String] = [:]
    private static var observer: Observer?

    /// 切换语言后调用
    static func relocalize() {
        titles = table(to: L10n.locale)
        guard let menu = NSApp.mainMenu else { return }
        walk(menu)
        // SwiftUI、AppKit 在菜单打开时会重新填标题，也会加新的项，随后再改一遍
        if observer == nil { observer = Observer() }
    }

    @MainActor private final class Observer: NSObject {
        override init() {
            super.init()
            for name in [NSMenu.didChangeItemNotification, NSMenu.didAddItemNotification] {
                NotificationCenter.default.addObserver(self, selector: #selector(changed), name: name, object: nil)
            }
        }

        @objc func changed(_ note: Notification) {
            guard let menu = note.object as? NSMenu, let i = note.userInfo?["NSMenuItemIndex"] as? Int,
                  menu.items.indices.contains(i), isInMainMenu(menu) else { return }
            rename(menu.items[i])
        }
    }

    static func table(to locale: Locale, appName: String = "Peerdeck") -> [String: String] {
        var out: [String: String] = [:]
        for s in sources {
            guard let bundle = Bundle(identifier: s.bundle) else { continue }
            func lookup(_ key: String, _ locale: Locale) -> String {
                String(localized: LocalizedStringResource(String.LocalizationValue(key), table: s.table, locale: locale, bundle: .atURL(bundle.bundleURL)))
                    .replacingOccurrences(of: "%@", with: appName)
            }
            for key in s.keys {
                let target = lookup(key, locale)
                for id in L10n.supported { out[lookup(key, Locale(identifier: id))] = target }
            }
        }
        return out
    }

    private static func walk(_ menu: NSMenu) {
        for item in menu.items {
            rename(item)
            if let sub = item.submenu { walk(sub) }
        }
    }

    private static func rename(_ item: NSMenuItem) {
        // 窗口列表里的项是窗口标题，不归这里管
        guard item.action != #selector(NSWindow.makeKeyAndOrderFront(_:)) else { return }
        if let t = titles[item.title], t != item.title { item.title = t }
        // 菜单栏上显示的是子菜单自己的标题
        if let sub = item.submenu, let t = titles[sub.title], t != sub.title { sub.title = t }
    }

    private static func isInMainMenu(_ menu: NSMenu) -> Bool {
        var m: NSMenu? = menu
        while let cur = m {
            if cur === NSApp.mainMenu { return true }
            m = cur.supermenu
        }
        return false
    }
}
