import Foundation
import Sparkle

// MARK: - 自动更新
//
// Sparkle：每天看一次 GitHub 上最新版本附带的 appcast.xml（Info.plist 的 SUFeedURL），有新版就弹出 Sparkle 自己的更新窗口，
// 下载、校验签名（SUPublicEDKey，私钥在发布那台 Mac 的钥匙串里）、替换、重新打开都是它做。appcast 由 scripts/release.sh 生成。
// 菜单「Eyeline › 检查更新…」随时手动查；设置里能关掉自动检查。
// 开发版（Debug）默认不查，免得装上的开发版被提示「更新」成发布版；要试就加 `-checkUpdates YES`。

final class Updater: ObservableObject {
    static let shared = Updater()

    private let controller: SPUStandardUpdaterController
    /// Debug 版一开始没启动，手动查的时候再启动。
    private var started: Bool

    /// 每天自动检查一次。
    @Published var automaticallyChecks: Bool {
        didSet { controller.updater.automaticallyChecksForUpdates = automaticallyChecks }
    }

    private init() {
        #if DEBUG
        let start = UserDefaults.standard.bool(forKey: "checkUpdates")
        #else
        let start = true
        #endif
        controller = SPUStandardUpdaterController(startingUpdater: start, updaterDelegate: nil, userDriverDelegate: nil)
        started = start
        automaticallyChecks = controller.updater.automaticallyChecksForUpdates
    }

    /// 菜单里的「检查更新…」：马上查一次，有没有新版都会告诉你。
    func check() {
        if !started {
            controller.startUpdater()
            started = true
        }
        controller.checkForUpdates(nil)
    }
}
