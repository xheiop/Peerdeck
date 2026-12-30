import L10n
import SwiftUI

/// 界面语言：跟随系统，或者固定成英文 / 简体中文。选了立即生效，不用重启。
///
/// 两件事一起做：
/// - 写 app 偏好域里的 AppleLanguages（mac「系统设置 › 语言与地区 › App」、iOS「设置 › Peerdeck › 语言」改的也是它），
///   下次启动、系统提供的文字、系统设置里看到的都和这里一致；
/// - 换掉 L10n 里的当前语言，界面立刻重画（L("…")、TorrentKit 的文案、日期和数字；SwiftUI 字面量见 followsAppLanguage）。
enum AppLanguage: String, CaseIterable, Identifiable {
    case system = ""
    case english = "en"
    case simplifiedChinese = "zh-Hans"

    var id: String { rawValue }

    /// 选项名：语言本身用自己的文字写，不翻译
    var nativeName: String? {
        switch self {
        case .system: nil
        case .english: "English"
        case .simplifiedChinese: "简体中文"
        }
    }

    private static let key = "AppleLanguages"

    /// 现在保存的选择。只看 app 自己的偏好域：UserDefaults.standard 读不到时会落到全局域，那就分不清是不是跟随系统了
    static var saved: AppLanguage {
        guard let id = Bundle.main.bundleIdentifier else { return .system }
        return from(UserDefaults.standard.persistentDomain(forName: id)?[key])
    }

    static func from(_ stored: Any?) -> AppLanguage {
        guard let first = (stored as? [String])?.first else { return .system }
        if first.hasPrefix("zh") { return .simplifiedChinese }
        if first.hasPrefix("en") { return .english }
        return .system
    }

    /// 设置里的选择器用它：语言变了会重新读
    @MainActor static var selection: Binding<AppLanguage> {
        Binding { _ = L10n.locale; return saved } set: { save($0) }
    }

    /// 现在界面用的是哪个选择
    @MainActor private static var applied = saved

    @MainActor static func save(_ lang: AppLanguage) {
        if lang == .system {
            UserDefaults.standard.removeObject(forKey: key)
        } else {
            UserDefaults.standard.set([lang.rawValue], forKey: key)
        }
        apply(lang)
        #if os(iOS)
        shareWithExtension(lang)
        #endif
    }

    /// 跟随系统时按偏好列表选（app 偏好域里的已经删掉，读到的就是系统的列表，不需要重启）
    @MainActor private static func apply(_ lang: AppLanguage) {
        applied = lang
        show(lang == .system ? L10n.bestLanguage(for: Locale.preferredLanguages) : lang.rawValue)
    }

    /// 只换当前显示的语言，不写偏好（调试开关 TC_DEBUG_LANGUAGE 也用它）
    @MainActor static func show(_ id: String) {
        L10n.setLanguage(id)
        #if os(macOS)
        SystemMenus.relocalize()
        #endif
    }

    #if os(macOS)
    /// 启动时和 app 回到前台时调用：开着的时候在「系统设置 › 语言与地区 › App」里改了，也跟过来（iOS 会由系统重启 app）
    @MainActor static func refresh() {
        let now = saved
        if now != applied { apply(now) }
    }
    #endif

    #if os(iOS)
    /// 分享扩展有自己的偏好域，写一份到 App Group 让它照着用（见 ShareExtension/FollowAppLanguage.m）。
    /// app 每次启动也写一次：用户可能是在系统「设置 › Peerdeck › 语言」里改的
    static func shareWithExtension(_ lang: AppLanguage = saved) {
        UserDefaults(suiteName: AppData.appGroup)?.set(lang.rawValue, forKey: "language")
    }

    /// 分享扩展每次打开时调用：扩展进程会被系统留着重用，期间 app 里可能换过语言。
    /// 跟随系统时用 FollowAppLanguage.m 记下的系统语言列表（AppleLanguages 可能已经被它换掉了）
    @MainActor static func followApp() {
        let id = UserDefaults(suiteName: AppData.appGroup)?.string(forKey: "language") ?? ""
        show(id.isEmpty ? L10n.bestLanguage(for: UserDefaults.standard.stringArray(forKey: "PDSystemLanguages") ?? Locale.preferredLanguages) : id)
    }
    #endif
}

extension View {
    /// 每个窗口 / 场景的根视图，以及每个 sheet、popover 的内容都要加（mac 上它们不继承窗口的 locale，实测 macOS 27.2；alert 会跟随）：SwiftUI 的字面量文案、数字和日期按环境里的 locale 显示。
    /// 只换环境值，不重建视图，所以选中项、导航位置、滚动位置都留着
    func followsAppLanguage() -> some View { modifier(FollowsAppLanguage()) }
}

private struct FollowsAppLanguage: ViewModifier {
    func body(content: Content) -> some View { content.environment(\.locale, L10n.locale) }
}
