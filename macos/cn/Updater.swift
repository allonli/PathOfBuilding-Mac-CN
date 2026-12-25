// 仅管理双语应用包，官方核心仍由 PoB 维护。由用户点击更新并正常退出后才进行替换。
import AppKit
import CryptoKit
import Foundation

let appName = "PoB2 Bilingual"
let appID = "me.allon.PoB2Bilingual"
let files = FileManager.default
let env = ProcessInfo.processInfo.environment

enum UpdateError: Error { case archive, invalid, install, busy, rollback, command(Int32) }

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
    guard p.terminationStatus == 0 else { throw UpdateError.command(p.terminationStatus) }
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

func verifyArchive(_ zip: URL, _ size: UInt64, _ expected: String) throws {
    let input = try FileHandle(forReadingFrom: zip)
    defer { try? input.close() }
    guard try input.seekToEnd() == size else { throw UpdateError.archive }
    try input.seek(toOffset: 0)
    var sha = SHA256()
    while let chunk = try input.read(upToCount: 1 << 20), !chunk.isEmpty { sha.update(data: chunk) }
    let digest = sha.finalize().map { String(format: "%02x", $0) }.joined()
    guard digest == expected else { throw UpdateError.archive }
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
    static let pid = getppid()
    static let app = URL(fileURLWithPath: CommandLine.arguments[0]).resolvingSymlinksInPath()
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    static let support = env["POB_MAC_USER_DIR"].map { URL(fileURLWithPath: $0) } ??
        files.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/PathOfBuildingMacPoE2CN")
    static let updates = support.appendingPathComponent("Updates")
    static func start(_ nonce: String?) async throws -> NSRunningApplication {
        let config = NSWorkspace.OpenConfiguration()
        config.createsNewApplicationInstance = true
        if let nonce { config.environment = ["POB_UPDATE_BOOT": nonce] }
        #if UPDATER_TESTS
        config.environment["HOME"] = env["HOME"]
        config.environment["POB_SKIP_UPDATE"] = "1"
        config.activates = false
        #endif
        return try await NSWorkspace.shared.openApplication(at: app, configuration: config)
    }
    static var appRunning: Bool {
        // 辅助程序也在 .app 内，macOS 给它登记了相同的包标识。
        NSRunningApplication.runningApplications(withBundleIdentifier: appID).contains {
            $0.processIdentifier != getpid() && !$0.isTerminated &&
            $0.bundleURL?.resolvingSymlinksInPath().path == app.path
        }
    }
    static func install(_ candidate: URL, _ current: AppInfo, _ label: String) async throws {
        // 等待用户自己保存并退出。再次校验，防止等待期间包或当前安装发生变化。
        while pid > 1 && getppid() == pid { try await Task.sleep(nanoseconds: 500_000_000) }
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


    static func main() async {
        _ = pid // 在解压前记录父进程，用户可能在校验期间退出。
        do { try await update() }
        catch { fputs("PoB2 update: \(error)\n", stderr); exit(1) }
    }

    static func update() async throws {
        let args = CommandLine.arguments
        let current = try AppInfo.read(app)
        if args.count == 1 {
            // 兼容 1.0 和 1.0.1 的整包更新启动确认。
            guard let nonce = env["POB_UPDATE_BOOT"], UUID(uuidString: nonce)?.uuidString == nonce else { return }
            try Data(current.CFBundleShortVersionString.utf8).write(to: updates.appendingPathComponent(nonce), options: .atomic)
            return
        }
        guard args.count == 5, ["prepare", "install"].contains(args[1]),
              let next = Version(args[2]), next > Version(current.CFBundleShortVersionString)!,
              args[3].range(of: "^[0-9a-f]{64}$", options: .regularExpression) != nil,
              let size = UInt64(args[4]), size > 0, size < 2147483648 else { throw UpdateError.invalid }
        let config = try Data(contentsOf: app.appendingPathComponent("Contents/Resources/cn/release.json"))
        guard let repository = (try JSONSerialization.jsonObject(with: config) as? [String:Any])?["repository"] as? String,
              repository.range(of: "^allonli/[A-Za-z0-9-]+$", options: .regularExpression) != nil else { throw UpdateError.invalid }
        try files.createDirectory(at: updates, withIntermediateDirectories: true)
        let lock = open(updates.appendingPathComponent(".package.lock").path, O_CREAT | O_RDWR | O_NOFOLLOW | O_CLOEXEC, 0o600)
        guard lock >= 0, flock(lock, LOCK_EX | LOCK_NB) == 0 else { throw UpdateError.busy }
        defer { close(lock) }
        let archive = updates.appendingPathComponent("PoB2-\(args[3]).zip")
        if (try? archive.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) == true { throw UpdateError.invalid }
        if args[1] == "prepare" {
            let address = "https://github.com/\(repository)/releases/download/cn-v\(args[2])/PoB2-Bilingual.zip"
            func length() -> UInt64 {
                (try? files.attributesOfItem(atPath: archive.path)[.size] as? NSNumber)?.uint64Value ?? 0
            }
            let offset = length()
            if offset < size {
                // 部分系统 curl 开启 --retry 后会把 HTTP 失败报告为成功。由应用负责重试。
                let options = ["-fsSL", "--proto", "=https", "--proto-redir", "=https",
                    "--connect-timeout", "15", "--max-time", "1800", "--speed-limit", "1024", "--speed-time", "45",
                    "--output", archive.path, address]
                var restart = offset == 0
                if !restart {
                    do {
                        try command("/usr/bin/curl", ["-q", "--continue-at", "-"] + options)
                    } catch UpdateError.command(33) {
                        // 代理拒绝 Range 时只重新下载一次，普通断网保留已有部分。
                        restart = true
                    }
                }
                if restart { try command("/usr/bin/curl", ["-q"] + options) }
                guard length() >= size else { throw UpdateError.archive }
            }
        }
        do { try verifyArchive(archive, size, args[3]) }
        catch { try? files.removeItem(at: archive); throw error }
        if args[1] == "prepare" { return }
        let staging = updates.appendingPathComponent(UUID().uuidString)
        try files.createDirectory(at: staging, withIntermediateDirectories: false)
        defer { try? files.removeItem(at: staging) }
        try command("/usr/bin/ditto", ["-x", "-k", "--norsrc", "--noextattr", archive.path, staging.path])
        let candidate = staging.appendingPathComponent(appName + ".app")
        try verify(candidate, args[2], current)
        try await install(candidate, current, args[2])
        try? files.removeItem(at: archive)
    }
}
