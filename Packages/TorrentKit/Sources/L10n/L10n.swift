import Foundation
import Observation
import os

/// 当前界面语言，切换后不用重启。
///
/// 系统的 `String(localized:)`、`Locale.current` 只认进程启动时的语言，所以文案和格式化都要经过这里：
/// - 查字符串：`L10n.string(_:)`（app 里是 `L("…")`），按 `locale` 的语言查主 bundle 的字符串表。
/// - 数字、日期：格式化时带上 `L10n.locale`。
/// - SwiftUI 的字面量：根视图设 `.environment(\.locale, L10n.locale)`。
///
/// `locale` 可以被 Observation 观察：SwiftUI 视图在 body 里用到了它（包括间接经过 `L`），切换后会自己重画。
public enum L10n {
    /// 和 Localizable.xcstrings 里的语言一致
    public static let supported = ["en", "zh-Hans"]

    public static var locale: Locale { State.shared.locale }

    /// 换界面语言。在主线程调用（SwiftUI 会立刻重画）
    @MainActor public static func setLanguage(_ id: String) { State.shared.set(locale(language: id)) }

    /// 查一条文案。参数里嵌套的 LocalizedStringResource 也会用同一种语言
    public static func string(_ resource: LocalizedStringResource) -> String {
        var r = resource
        r.locale = locale
        return String(localized: r)
    }

    /// 语言偏好列表里最合适的一种，规则和系统启动 app 时一样；都不支持时是英文
    public static func bestLanguage(for preferences: [String]) -> String {
        Bundle.preferredLocalizations(from: supported, forPreferences: preferences).first ?? "en"
    }

    /// 只换语言，地区（日期、数字写法）和 24 小时制跟随系统，和用这种语言重新启动时的 `Locale.current` 一样
    static func locale(language id: String, base: Locale = .current) -> Locale {
        let want = Locale.Language(identifier: id)
        if base.language.languageCode == want.languageCode, base.language.script == want.script { return base }
        let region = base.region
        var c = Locale.Components(identifier: region.map { "\(id)_\($0.identifier)" } ?? id)
        // 用户在系统里改过 12 / 24 小时制时才写进去，否则用新语言 + 地区的默认值
        if base.hourCycle != Locale(identifier: base.identifier).hourCycle { c.hourCycle = base.hourCycle }
        return Locale(components: c)
    }

    private final class State: Observable, Sendable {
        static let shared = State()
        private let registrar = ObservationRegistrar()
        private let value = OSAllocatedUnfairLock(initialState: L10n.locale(language: L10n.bestLanguage(for: Locale.preferredLanguages)))

        var locale: Locale {
            registrar.access(self, keyPath: \.locale)
            return value.withLock { $0 }
        }

        func set(_ new: Locale) {
            registrar.withMutation(of: self, keyPath: \.locale) { value.withLock { $0 = new } }
        }
    }
}

extension LocalizedStringResource {
    /// 不翻译的文字（服务器返回的原文、系统给的错误描述）
    public static func verbatim(_ s: String) -> LocalizedStringResource { "\(s)" }

    /// 系统给的错误描述。`localizedDescription` 的语言在进程启动时就定了，切换语言后会中英混排，
    /// 所以网络错误改从 CFNetwork 自己的字符串表里按当前语言查；表里没有的错误码用系统原文
    public static func system(_ error: any Error) -> LocalizedStringResource {
        guard let e = error as? URLError, let bundle = Bundle(identifier: "com.apple.CFNetwork") else { return .verbatim(error.localizedDescription) }
        let key = "Err\(e.errorCode)"
        let r = LocalizedStringResource(String.LocalizationValue(key), table: "Localizable", bundle: .atURL(bundle.bundleURL))
        return L10n.string(r) == key ? .verbatim(e.localizedDescription) : r
    }
}
