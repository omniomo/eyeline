import XCTest

/// 八种界面语言：示例讲稿、自动识别语言。
final class LanguageTests: XCTestCase {
    func testAutomaticSpeechLanguageFollowsTheScript() {
        let expected = ["en": "en-US", "zh-Hans": "zh-CN", "zh-Hant": "zh-TW", "ja": "ja-JP",
                        "ko": "ko-KR", "fr": "fr-FR", "de": "de-DE", "es": "es-ES"]
        XCTAssertEqual(Set(Samples.all.keys), Set(expected.keys))
        for (code, sample) in Samples.all {
            XCTAssertEqual(ScriptLanguage.guess(Script(text: sample)), expected[code], code)
        }
        XCTAssertEqual(ScriptLanguage.guess(Script(text: "Olá a todos! Hoje vamos falar sobre como gravar vídeos olhando para a câmera, sem decorar o texto.")), "pt-BR")
        // 中文稿子里夹一两个假名，还是中文
        XCTAssertEqual(ScriptLanguage.guess(Script(text: "今天我们聊一聊怎么对着镜头说话，比如「の」这个字。")), "zh-CN")
        XCTAssertNil(ScriptLanguage.guess(Script(text: "")))
    }

    func testEverySampleHasAPauseAndANote() {
        for (code, sample) in Samples.all {
            let script = Script(text: sample)
            XCTAssertFalse(script.pauses.isEmpty, "\(code): //")
            XCTAssertTrue(script.spans.contains { $0.kind == .note }, "\(code): 括号里的字")
            XCTAssertGreaterThan(script.count, 20, code)
        }
    }
}
