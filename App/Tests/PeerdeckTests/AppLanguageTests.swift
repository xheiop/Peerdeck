import AppKit
import Foundation
import L10n
import SwiftUI
import Testing
@testable import Peerdeck

/// 不重启切换语言。测试进程的主 bundle 没有字符串表，所以查我们自己的文案放在 app 里验证，
/// 这里测：读保存的选择、日期数字跟着变、存着的文案显示时才生成、系统菜单的译文表
@MainActor @Suite(.serialized) struct AppLanguageTests {
    private func with(_ id: String, _ body: () throws -> Void) rethrows {
        let old = L10n.bestLanguage(for: [L10n.locale.identifier])
        defer { L10n.setLanguage(old) }
        L10n.setLanguage(id)
        try body()
    }

    @Test func readsSavedChoice() {
        #expect(AppLanguage.from(nil) == .system)
        #expect(AppLanguage.from([String]()) == .system)
        #expect(AppLanguage.from(["zh-Hans"]) == .simplifiedChinese)
        // 系统设置里选的会带地区，后面还可能跟着别的语言
        #expect(AppLanguage.from(["zh-Hans-CN", "en-US"]) == .simplifiedChinese)
        #expect(AppLanguage.from(["en-GB"]) == .english)
        #expect(AppLanguage.from(["de-DE"]) == .system)
    }

    @Test func datesFollowLanguage() {
        // 地区跟随系统，所以和按同一地区拼出来的 Locale 比，不写死
        for id in L10n.supported {
            with(id) {
                let want = Date(timeIntervalSince1970: 1_700_000_000).formatted(Date.FormatStyle(date: .numeric, time: .shortened, locale: L10n.locale))
                #expect(Fmt.date(1_700_000_000) == want)
                #expect(L10n.locale.region == Locale.current.region)
            }
        }
    }

    /// 不到 1 KB 的自己写，1 KB 起交给 ByteCountFormatter，拆成数字和单位时要对得上
    @Test func bytesSplitIntoValueAndUnit() {
        with("en") {
            #expect(Fmt.bytes(0) == "0")
            #expect(Fmt.bytes(512) == "512 bytes")
            #expect(Fmt.bytesParts(512) == ("512", "bytes"))
            #expect(Fmt.bytes(1024) == ByteCountFormatter.string(fromByteCount: 1024, countStyle: .binary))
            #expect(Fmt.bytesParts(0) == ("0", ""))
        }
    }

    @Test func storedTextIsRenderedWhenShown() {
        let text = LiveText(L10n.locale.language.languageCode?.identifier ?? "")
        with("en") { #expect(text.text == "en") }
        with("zh-Hans") { #expect(text.text == "zh") }
        #expect(LiveText("a") == LiveText("a"))
        #expect(LiveText("a") != LiveText("b"))
    }

    /// 键名写错或系统改名时，查出来的是键本身，中英文会一样
    @Test func systemMenuTitlesTranslateBothWays() {
        let zh = SystemMenus.table(to: Locale(identifier: "zh-Hans"))
        let en = SystemMenus.table(to: Locale(identifier: "en"))
        #expect(zh["Quit Peerdeck"] == "退出Peerdeck")
        #expect(en["退出Peerdeck"] == "Quit Peerdeck")
        #expect(zh["File"] == "文件")
        #expect(en["文件"] == "File")
        // 已经是目标语言的保持不变，来回切换不会乱
        #expect(zh["文件"] == "文件")
        for (title, target) in zh { #expect(zh[target] == target, "\(title)") }
        for (title, target) in en { #expect(en[target] == target, "\(title)") }
    }
}
