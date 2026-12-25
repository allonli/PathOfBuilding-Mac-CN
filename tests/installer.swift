// 只对临时副本调用正式安装流程。退出验收窗口前逐个核对完整应用路径。
import AppKit

@main
@MainActor
struct InstallerQA {
    static func main() async throws {
        guard let home = env["HOME"], Updater.app.path.hasPrefix(URL(fileURLWithPath: home).resolvingSymlinksInPath().path + "/"),
              env["POB_SKIP_UPDATE"] == "1" else { exit(2) }
        var success = false
        do {
            try await Updater.update()
            success = true
        } catch UpdateError.rollback {
            print("ROLLBACK")
        } catch {
            fputs("InstallerQA: \(error)\n", stderr)
        }
        for running in NSRunningApplication.runningApplications(withBundleIdentifier: appID) {
            guard running.bundleURL?.resolvingSymlinksInPath().path == Updater.app.path,
                  running.processIdentifier != getpid() else { continue }
            _ = running.terminate()
        }
        for _ in 0..<100 where Updater.appRunning {
            try await Task.sleep(nanoseconds: 100_000_000)
        }
        guard !Updater.appRunning else { exit(5) }
        if success { print("INSTALLED") }
        exit(success ? 0 : 1)
    }
}
