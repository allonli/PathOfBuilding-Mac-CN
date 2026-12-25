import Foundation

// 1.0 和 1.0.1 在换包前会核对这个可执行文件，并等待启动确认。日常核心更新完全由 PoB 处理。
@main
struct ConfirmUpgrade {
    static func main() throws {
        let env = ProcessInfo.processInfo.environment
        guard let nonce = env["POB_UPDATE_BOOT"], UUID(uuidString: nonce)?.uuidString == nonce,
              let directory = env["POB_MAC_USER_DIR"],
              let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
              Bundle.main.bundleIdentifier == "me.allon.PoB2Bilingual" else { return }
        let target = URL(fileURLWithPath: directory).appendingPathComponent("Updates").appendingPathComponent(nonce)
        try Data(version.utf8).write(to: target, options: .atomic)
    }
}
