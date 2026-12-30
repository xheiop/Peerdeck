import Foundation
import Observation
import Testing
@testable import L10n
@testable import TorrentKit

/// 主 bundle 里没有字符串表（测试进程），所以这里只测选语言、拼 Locale 和观察；查表在 app 里验证
@MainActor @Suite(.serialized) struct L10nTests {
    @Test func picksSupportedLanguage() {
        #expect(L10n.bestLanguage(for: ["zh-Hans-CN", "en"]) == "zh-Hans")
        #expect(L10n.bestLanguage(for: ["de-DE", "zh-Hans"]) == "zh-Hans")
        #expect(L10n.bestLanguage(for: ["en-GB"]) == "en")
        #expect(L10n.bestLanguage(for: ["de-DE"]) == "en")
        #expect(L10n.bestLanguage(for: []) == "en")
    }

    @Test func keepsRegionWhenSwitchingLanguage() {
        let zh = L10n.locale(language: "zh-Hans", base: Locale(identifier: "en_CN"))
        #expect(zh.language.languageCode == .chinese)
        #expect(zh.region == .chinaMainland)
        let en = L10n.locale(language: "en", base: Locale(identifier: "zh-Hans_US"))
        #expect(en.identifier == "en_US")
        // 语言没变时原样返回，保留用户的其他设置
        let base = Locale(identifier: "en_GB")
        #expect(L10n.locale(language: "en", base: base) == base)
        // 12 / 24 小时制用新语言 + 地区的默认值
        #expect(L10n.locale(language: "en", base: Locale(identifier: "zh-Hans_US")).hourCycle == .oneToTwelve)
    }

    @Test func switchingNotifiesObservers() async {
        let old = L10n.locale
        defer { L10n.setLanguage(old.language.languageCode == .chinese ? "zh-Hans" : "en") }
        L10n.setLanguage("en")
        await confirmation { changed in
            withObservationTracking { _ = L10n.string("Stop") } onChange: { changed() }
            L10n.setLanguage("zh-Hans")
        }
        #expect(L10n.locale.language.languageCode == .chinese)
    }

    /// 错误里存的是 LocalizedStringResource，显示时才查；嵌套的文案和带 % 的原文都能正常显示
    @Test func errorsRenderLazily() {
        #expect(ClientError.unexpectedResponse(.verbatim("a % b")).description == "Unexpected server response: a % b")
        #expect(TransportError.unreachable("Timed out").description == "Can’t connect: Timed out")
        #expect(TransportError.unreachable("Timed out") == .unreachable("Timed out"))
    }

    /// 系统的网络错误按当前语言显示，不受进程启动语言影响；表里没有的错误码用原文，不能显示成键名
    @Test func systemNetworkErrorsFollowLanguage() {
        let old = L10n.locale
        defer { L10n.setLanguage(old.language.languageCode == .chinese ? "zh-Hans" : "en") }
        let e = TransportError.unreachable(.system(URLError(.cannotParseResponse)))
        L10n.setLanguage("zh-Hans")
        let zh = e.description
        L10n.setLanguage("en")
        let en = e.description
        #expect(zh.contains("无法解析响应"))
        #expect(en.contains("cannot parse response"))
        #expect(!L10n.string(.system(URLError(URLError.Code(rawValue: -999_999)))).hasPrefix("Err"))
    }
}
