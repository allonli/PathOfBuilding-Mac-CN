// 双语版只信任本仓库的正式整包，不使用会改写运行目录的上游增量更新器。
import AppKit
import CryptoKit
import Foundation

let repository = "allonli/PathOfBuilding-Mac-CN"
let appName = "PoB2 Bilingual"
let appID = "me.allon.PoB2Bilingual"
let archiveName = "PoB2-Bilingual.zip"
let files = FileManager.default
let env = ProcessInfo.processInfo.environment
let session = URLSession(configuration: .ephemeral)

enum UpdateError: Error { case feed, archive, invalid, install, busy, rollback, cancelled, limited(Date) }

// 共享出口也可能耗尽匿名额度。遵守服务端给的时间，避免用户重复点检查继续发请求。
func retryDate(_ response: HTTPURLResponse, now: Date = Date()) -> Date? {
    guard response.statusCode == 403 || response.statusCode == 429 else { return nil }
    if let value = response.value(forHTTPHeaderField: "Retry-After"), let delay = Int(value), delay > 0 {
        return now.addingTimeInterval(TimeInterval(delay))
    }
    if response.value(forHTTPHeaderField: "X-RateLimit-Remaining") == "0" {
        if let value = response.value(forHTTPHeaderField: "X-RateLimit-Reset"), let epoch = Int(value) {
            let reset = Date(timeIntervalSince1970: TimeInterval(epoch))
            if reset > now { return reset }
        }
        return now.addingTimeInterval(60)
    }
    return response.statusCode == 429 ? now.addingTimeInterval(60) : nil
}

struct Version: Comparable {
    let numbers: [Int]
    init?(_ text: String) {
        let parts = text.split(separator: ".", omittingEmptySubsequences: false)
        let values = parts.compactMap { Int($0) }
        guard (2...3).contains(parts.count), values.count == parts.count, values.allSatisfy({ $0 >= 0 }),
              values.map(String.init).joined(separator: ".") == text else { return nil }
        numbers = values.count == 2 ? values + [0] : values
    }
    static func < (left: Self, right: Self) -> Bool { left.numbers.lexicographicallyPrecedes(right.numbers) }
}

struct Release: Decodable {
    struct Asset: Decodable {
        let name: String
        let browser_download_url: String
        let size: Int
        let digest: String?
        let state: String
    }
    let tag_name: String
    let draft, prerelease: Bool
    let assets: [Asset]
    var label: String { String(tag_name.dropFirst(4)) }
    var version: Version? {
        guard !draft, !prerelease, tag_name.hasPrefix("cn-v") else { return nil }
        return Version(label)
    }
    func asset() throws -> Asset {
        let expected = "https://github.com/\(repository)/releases/download/\(tag_name)/\(archiveName)"
        guard version != nil, let asset = assets.first(where: { $0.name == archiveName }),
              asset.browser_download_url == expected, asset.state == "uploaded", asset.size > 0,
              asset.digest?.range(of: "^sha256:[0-9a-f]{64}$", options: .regularExpression) != nil
        else { throw UpdateError.feed }
        return asset
    }
    static func latest(_ data: Data) throws -> Release {
        let releases = try JSONDecoder().decode([Release].self, from: data)
        guard let result = releases.filter({ $0.version != nil }).max(by: { $0.version! < $1.version! })
        else { throw UpdateError.feed }
        return result
    }
}

struct AppInfo: Decodable, Equatable {
    let CFBundleShortVersionString, CFBundleVersion, PoBCoreVersion: String
    let CFBundleExecutable, CFBundleIdentifier: String
    static func read(_ app: URL) throws -> Self {
        let path = app.appendingPathComponent("Contents/Info.plist")
        let info = try PropertyListDecoder().decode(Self.self, from: Data(contentsOf: path))
        guard info.CFBundleIdentifier == appID, info.CFBundleExecutable == appName,
              Version(info.CFBundleShortVersionString) != nil, Version(info.PoBCoreVersion) != nil,
              Int(info.CFBundleVersion) != nil else { throw UpdateError.invalid }
        return info
    }
}

func command(_ tool: String, _ args: [String]) throws {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: tool)
    p.arguments = args
    try p.run()
    p.waitUntilExit()
    guard p.terminationStatus == 0 else { throw UpdateError.invalid }
}

func verify(_ candidate: URL, _ label: String, _ current: AppInfo) throws {
    let info = try AppInfo.read(candidate)
    guard info.CFBundleShortVersionString == label,
          Version(label)! > Version(current.CFBundleShortVersionString)!,
          Int(info.CFBundleVersion)! > Int(current.CFBundleVersion)!,
          Version(info.PoBCoreVersion)! >= Version(current.PoBCoreVersion)!,
          files.isExecutableFile(atPath: candidate.appendingPathComponent("Contents/MacOS/pob2-update").path)
    else { throw UpdateError.invalid }
    let resources = candidate.appendingPathComponent("Contents/Resources")
    let manifest = try XMLDocument(contentsOf: resources.appendingPathComponent("src/manifest.xml"))
    guard let core = manifest.rootElement()?.elements(forName: "Version").first,
          core.attribute(forName: "number")?.stringValue == info.PoBCoreVersion,
          core.attribute(forName: "platform")?.stringValue == "macos",
          files.fileExists(atPath: resources.appendingPathComponent("cn/dictionary.tsv").path)
    else { throw UpdateError.invalid }
    try command("/usr/bin/codesign", ["--verify", "--deep", "--strict", candidate.path])
}

func unpack(_ zip: URL, _ asset: Release.Asset, to directory: URL) throws {
    let input = try FileHandle(forReadingFrom: zip)
    defer { try? input.close() }
    guard try input.seekToEnd() == UInt64(asset.size) else { throw UpdateError.archive }
    try input.seek(toOffset: 0)
    var sha = SHA256()
    while let chunk = try input.read(upToCount: 1 << 20), !chunk.isEmpty { sha.update(data: chunk) }
    let digest = sha.finalize().map { String(format: "%02x", $0) }.joined()
    guard "sha256:" + digest == asset.digest else { throw UpdateError.archive }
    try command("/usr/bin/ditto", ["-x", "-k", "--norsrc", "--noextattr", zip.path, directory.path])
}

func swap(_ app: URL, _ other: URL) throws {
    guard renamex_np(app.path, other.path, UInt32(RENAME_SWAP)) == 0 else { throw UpdateError.install }
}

func park(_ source: URL, at target: URL) throws {
    if files.fileExists(atPath: target.path) {
        try swap(source, target)
    } else {
        try files.moveItem(at: source, to: target)
    }
}

#if !UPDATER_TESTS
@main
#endif
@MainActor
struct Updater {
    static let mode = CommandLine.arguments.last ?? "zh"
    static let background = CommandLine.arguments.dropFirst().first == "--background"
    static let pid = getppid()
    static let app = URL(fileURLWithPath: CommandLine.arguments[0]).resolvingSymlinksInPath()
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    static let support = env["POB_MAC_USER_DIR"].map { URL(fileURLWithPath: $0) } ??
        files.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/PathOfBuildingMacPoE2CN")
    static let updates = support.appendingPathComponent("Updates")
    static let stamp = updates.appendingPathComponent("last-check")

    static func loc(_ en: String, _ zh: String) -> String {
        if mode == "en" { return en }
        let cn = mode.hasSuffix("tw") ? zh.applyingTransform(StringTransform("Hans-Hant"), reverse: false) ?? zh : zh
        return mode.hasPrefix("both") ? cn + "\n" + en : cn
    }
    static func alert(_ title: String, _ message: String = "", _ accept: String? = nil) -> Bool {
        // 无更新时，后台查询无需向启动服务注册第二个应用窗口。
        if NSApp == nil {
            _ = NSApplication.shared
            NSApp.setActivationPolicy(.accessory)
            NSApp.finishLaunching()
        }
        let a = NSAlert()
        a.messageText = title
        a.informativeText = message
        a.addButton(withTitle: accept ?? loc("OK", "好"))
        if accept != nil { a.addButton(withTitle: loc("Later", "稍后")) }
        NSApp.activate(ignoringOtherApps: true)
        return a.runModal() == .alertFirstButtonReturn
    }

    // URLSession 临时文件仅在回调内有效。下载、验包和签名检查都在后台完成。
    static func prepare(_ release: Release, _ current: AppInfo, _ directory: URL, _ candidate: URL) throws {
        let asset = try release.asset()
        let panel = NSAlert()
        panel.messageText = loc("Getting \(appName) \(release.label)", "正在下载双语版 \(release.label)")
        panel.addButton(withTitle: loc("Cancel", "取消"))
        let meter = NSProgressIndicator(frame: NSRect(x: 0, y: 0, width: 310, height: 18))
        meter.isIndeterminate = false
        meter.maxValue = Double(asset.size)
        panel.accessoryView = meter
        let done = DispatchGroup()
        let verified = DispatchSemaphore(value: 0)
        done.enter()
        let task = session.downloadTask(with: URL(string: asset.browser_download_url)!) { url, response, error in
            defer { done.leave() }
            do {
                if error != nil { return }
                guard let url, let http = response as? HTTPURLResponse, http.statusCode == 200,
                      http.url?.scheme == "https" else { throw UpdateError.archive }
                try unpack(url, asset, to: directory)
                try verify(candidate, release.label, current)
                verified.signal()
            } catch { return }
        }
        let verifying = loc("Verifying the update…", "正在校验更新包…")
        let timer = Timer(timeInterval: 0.25, repeats: true) { _ in
            meter.doubleValue = Double(task.countOfBytesReceived)
            if meter.doubleValue >= meter.maxValue { panel.messageText = verifying }
            if done.wait(timeout: .now()) == .success {
                NSApp.stopModal(withCode: verified.wait(timeout: .now()) == .success ? .OK : .abort)
            }
        }
        RunLoop.main.add(timer, forMode: .modalPanel)
        task.resume()
        let response = panel.runModal()
        timer.invalidate()
        if response == .alertFirstButtonReturn {
            task.cancel()
            done.wait()
            throw UpdateError.cancelled
        }
        guard response == .OK else { throw UpdateError.archive }
    }

    static func start(_ nonce: String?) async throws -> NSRunningApplication {
        let config = NSWorkspace.OpenConfiguration()
        config.createsNewApplicationInstance = true
        if let nonce { config.environment = ["POB_UPDATE_BOOT": nonce] }
        return try await NSWorkspace.shared.openApplication(at: app, configuration: config)
    }
    static var appRunning: Bool {
        // 辅助程序也在 .app 内，macOS 给它登记了相同的包标识。
        NSRunningApplication.runningApplications(withBundleIdentifier: appID).contains {
            $0.processIdentifier != getpid() && !$0.isTerminated
        }
    }
    static func install(_ candidate: URL, _ current: AppInfo, _ label: String) async throws {
        // 等待用户自己保存并退出。再次校验，防止等待期间包或当前安装发生变化。
        NSRunningApplication(processIdentifier: pid)?.activate(options: [])
        while kill(pid, 0) == 0 { try await Task.sleep(nanoseconds: 500_000_000) }
        guard !appRunning, try AppInfo.read(app) == current else { throw UpdateError.busy }
        try verify(candidate, label, current)
        let backup = updates.appendingPathComponent("Previous.app")
        if files.fileExists(atPath: backup.path) { _ = try AppInfo.read(backup) }
        try swap(app, candidate)
        do {
            try park(candidate, at: backup)
        } catch {
            try swap(app, candidate)
            throw UpdateError.install
        }
        let nonce = UUID().uuidString
        let marker = updates.appendingPathComponent(nonce)
        defer { try? files.removeItem(at: marker) }
        do {
            try verify(app, label, current)
            let running = try await start(nonce)
            for _ in 0..<180 {
                if (try? String(contentsOf: marker, encoding: .utf8)) == label { return }
                if running.isTerminated { break }
                try await Task.sleep(nanoseconds: 500_000_000)
            }
            // 超时也不能强制结束可能持有未保存构筑的进程。
            guard running.isTerminated else { throw UpdateError.busy }
            throw UpdateError.invalid
        } catch {
            if appRunning { throw UpdateError.busy }
            try swap(app, backup)
            // 交换后备份路径里是启动失败的新包，不能让用户把它当作可恢复的旧版。
            try? park(backup, at: candidate)
            _ = try? await start(nil)
            throw UpdateError.rollback
        }
    }

    static func main() {
        run { await check() }
    }

    static func run(_ operation: @escaping @MainActor () async -> Void) {
        // AppKit 结束模态窗口会停止当前事件循环。等待保存退出和重启期间继续处理回调。
        RunLoop.main.add(Port(), forMode: .default)
        Task {
            await operation()
            exit(0)
        }
        while true { _ = RunLoop.main.run(mode: .default, before: .distantFuture) }
    }

    // 发布附件走独立下载通道。旧发布缺少清单或下载失败时仍可查询 Releases API。
    static func latestRelease(_ current: AppInfo) async throws -> Release {
        let index = "https://github.com/\(repository)/releases/latest/download/PoB2-Bilingual.json"
        let api = "https://api.github.com/repos/\(repository)/releases?per_page=30"
        do {
            return try await fetch(index, current, attachment: true)
        } catch {
            return try await fetch(api, current, attachment: false)
        }
    }

    static func fetch(_ address: String, _ current: AppInfo, attachment: Bool) async throws -> Release {
        // 两个端点各自遵守限流时间。正常启动不受上次检查成功时间的限制。
        let retry = updates.appendingPathComponent(attachment ? "retry-after-index" : "retry-after")
        if let data = try? Data(contentsOf: retry), let until = try? JSONDecoder().decode(Date.self, from: data),
           until > Date() { throw UpdateError.limited(until) }
        var request = URLRequest(url: URL(string: address)!)
        request.timeoutInterval = 20
        request.setValue("PoB2-Bilingual/\(current.CFBundleShortVersionString)", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, let url = http.url, url.scheme == "https",
              attachment ? ["github.com", "release-assets.githubusercontent.com", "objects.githubusercontent.com"]
                  .contains(url.host ?? "") : url == request.url else { throw UpdateError.feed }
        if let until = retryDate(http) {
            try? JSONEncoder().encode(until).write(to: retry, options: .atomic)
            throw UpdateError.limited(until)
        }
        guard http.statusCode == 200 else { throw UpdateError.feed }
        let release = try Release.latest(data)
        _ = try release.asset()
        try? files.removeItem(at: retry)
        return release
    }

    static func check() async {
        guard pid > 1 else { return }
        var interactive = !background
        do {
            let current = try AppInfo.read(app)
            try files.createDirectory(at: updates, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            let release = try await latestRelease(current)
            guard kill(pid, 0) == 0 else { return }
            let versions = loc("App \(current.CFBundleShortVersionString) · Core \(current.PoBCoreVersion)",
                               "双语版 \(current.CFBundleShortVersionString) · 核心 \(current.PoBCoreVersion)")
            if release.version! <= Version(current.CFBundleShortVersionString)! {
                try Data().write(to: stamp, options: .atomic)
                if interactive { _ = alert(loc("No newer bilingual release", "已是最新双语版"), versions) }
                return
            }
            try Data().write(to: stamp, options: .atomic)
            guard alert(loc("Update to \(release.label)?", "更新到双语版 \(release.label)？"),
                        versions + "\n" + loc("Your builds and settings are kept.", "保留构筑和设置。"),
                        loc("Download", "下载")) else { return }
            interactive = true
            let folder = updates.appendingPathComponent(UUID().uuidString)
            try files.createDirectory(at: folder, withIntermediateDirectories: false)
            let candidate = folder.appendingPathComponent(appName + ".app")
            defer {
                // 若安装与撤回都被文件系统拒绝，候选路径里可能是仅存的旧版。
                if (try? AppInfo.read(candidate)) != current { try? files.removeItem(at: folder) }
            }
            try prepare(release, current, folder, candidate)
            guard alert(loc("Ready to install", "更新包已通过校验"),
                        loc("Save your build and quit normally. The new version will reopen automatically.",
                            "请先保存构筑，再正常退出双语版。更新完成后会自动重新打开。"),
                        loc("Install on quit", "退出后安装")) else { return }
            try await install(candidate, current, release.label)
        } catch UpdateError.cancelled {
            return
        } catch {
            if !interactive { return }
            let message: String
            switch error {
            case UpdateError.limited(let until):
                let time = DateFormatter.localizedString(from: until, dateStyle: .none, timeStyle: .medium)
                message = loc("GitHub rate limit reached. Try again after \(time).", "更新请求已达限额，请在 \(time) 后重试。")
            case UpdateError.rollback: message = loc("Launch failed. Restored the previous version.", "启动失败，已恢复旧版。")
            case UpdateError.busy: message = loc("Another copy is open or startup is unconfirmed. Check the version after restarting.", "还有窗口在运行或启动尚未确认。请保存退出后重新打开，核对版本。")
            case UpdateError.archive, UpdateError.invalid: message = loc("Package verification failed. Retry later.", "下载或校验失败，请稍后重试。")
            case UpdateError.install: message = loc("Install failed. Move the app to Applications and retry.", "安装失败，请将双语版移至“应用程序”后重试。")
            default: message = loc("Check your connection and try again.", "无法检查更新，请检查网络后重试。")
            }
            _ = alert(loc("Update unavailable", "双语版更新未完成"), message)
        }
    }
}
