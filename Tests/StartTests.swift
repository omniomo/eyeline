import XCTest

/// 从哪开始：放好的 ▶ 改字时跟着走；播放键上那一句的样子。
final class StartTests: XCTestCase {
    func testPinFollowsEditsAbove() {
        let old = "第一句。\n第二句。\n第三句。"
        let pin = (old as NSString).range(of: "第三句").location
        // 上面加了一行：跟着往后挪
        let added = "开场白。\n" + old
        XCTAssertEqual(Script.rebase(pin, from: old, to: added), (added as NSString).range(of: "第三句").location)
        // 上面删了一句：跟着往前挪
        let removed = "第一句。\n第三句。"
        XCTAssertEqual(Script.rebase(pin, from: old, to: removed), (removed as NSString).range(of: "第三句").location)
        // 在这句前面紧挨着插了一句：还是这一句
        let before = "第一句。\n第二句。\n插一句。第三句。"
        XCTAssertEqual(Script.rebase(pin, from: old, to: before), (before as NSString).range(of: "第三句").location)
    }

    func testPinStaysWhenEditingBelow() {
        let old = "第一句。\n第二句。\n第三句。"
        let pin = (old as NSString).range(of: "第二句").location
        XCTAssertEqual(Script.rebase(pin, from: old, to: old + "\n第四句。"), pin)
        XCTAssertEqual(Script.rebase(pin, from: old, to: "第一句。\n第二句。\n改了。"), pin)
    }

    func testPinInsideAReplacedSentenceMovesToTheEdit() {
        let old = "第一句。\n第二句话很长。\n第三句。"
        let pin = (old as NSString).range(of: "话很长").location
        let new = "第一句。\n第二句。\n第三句。"
        XCTAssertEqual(Script.rebase(pin, from: old, to: new), (new as NSString).range(of: "。\n第三").location)
    }

    func testSentenceTextHasNoMarks() {
        let script = Script(text: "先看**成绩**。~~这句可以删~~ 吃饭：准时到岗 // 从不缺席。")
        XCTAssertEqual(script.sentenceText(ofToken: 0), "先看成绩")
        let eat = script.token(atRaw: ("先看**成绩**。~~这句可以删~~ 吃饭" as NSString).length - 2)
        XCTAssertFalse(script.sentenceText(ofToken: eat).contains("//"))
        XCTAssertFalse(script.sentenceText(ofToken: eat).contains("~~"))
    }
}
