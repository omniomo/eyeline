import Foundation
import NaturalLanguage

// MARK: - 稿子是哪种语言
//
// 识别语言选「自动」时用：谚文多是韩语；假名有一成以上是日语（中文里偶尔出现的一两个假名不算）；
// 汉字再分简体、繁体；拉丁字母的看是英、法、德、西、葡哪一种。

enum ScriptLanguage {
    /// 稿子是哪种语言（识别用的地区代码）；空稿子是 nil。
    static func guess(_ script: Script) -> String? {
        guard !script.isEmpty else { return nil }
        if script.isCJK {
            var hangul = 0, kana = 0, han = 0
            for scalar in script.text.unicodeScalars {
                let v = scalar.value
                if (0xAC00...0xD7AF).contains(v) { hangul += 1 } else if (0x3040...0x30FF).contains(v) { kana += 1 } else if Tokenizer.isHan(scalar) { han += 1 }
            }
            if hangul > kana + han { return "ko-KR" }
            // 日文里假名总有一成以上；中文里偶尔出现的一两个假名不算
            if kana * 10 >= kana + han { return "ja-JP" }
            let recognizer = NLLanguageRecognizer()
            recognizer.languageConstraints = [.simplifiedChinese, .traditionalChinese]
            recognizer.processString(script.text)
            return recognizer.dominantLanguage == .traditionalChinese ? "zh-TW" : "zh-CN"
        }
        let recognizer = NLLanguageRecognizer()
        recognizer.languageConstraints = [.english, .french, .german, .spanish, .portuguese]
        recognizer.processString(script.text)
        switch recognizer.dominantLanguage {
        case .french?: return "fr-FR"
        case .german?: return "de-DE"
        case .spanish?: return "es-ES"
        case .portuguese?: return "pt-BR"
        default: return "en-US"
        }
    }
}
