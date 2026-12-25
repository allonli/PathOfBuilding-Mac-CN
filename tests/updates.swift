import AppKit

@main
struct TestUpdates {
    static func reject(_ message: String, _ test: () throws -> Void) {
        do {
            try test()
            fatalError(message)
        } catch {}
    }
    @MainActor static func main() throws {
        let args = CommandLine.arguments
        let zip = URL(fileURLWithPath: args[1])
        let folder = URL(fileURLWithPath: args[2])
        let label = args[3], digest = args[4], core = args[5]
        let tag = "cn-v" + label
        let address = "https://github.com/\(repository)/releases/download/\(tag)/\(archiveName)"
        let now = Date(timeIntervalSince1970: 1000)
        func retry(_ status: Int, _ headers: [String: String]) -> Date? {
            retryDate(HTTPURLResponse(url: URL(string: address)!, statusCode: status,
                                      httpVersion: nil, headerFields: headers)!, now: now)
        }
        let exhausted = ["x-ratelimit-remaining": "0", "x-ratelimit-reset": "1120"]
        precondition(retry(200, exhausted) == nil && retry(403, [:]) == nil)
        precondition(retry(403, exhausted) == now.addingTimeInterval(120))
        precondition(retry(429, ["Retry-After": "45"]) == now.addingTimeInterval(45))
        precondition(retry(429, [:]) == now.addingTimeInterval(60))
        let size = try zip.resourceValues(forKeys: [.fileSizeKey]).fileSize!
        func feed(_ url: String, _ checksum: String) throws -> Release {
            let file: [String: Any] = ["name": archiveName, "browser_download_url": url,
                                       "size": size, "state": "uploaded", "digest": checksum]
            let entries: [[String: Any]] = [
                ["tag_name": "cn-v999.0", "draft": true, "prerelease": false, "assets": []],
                ["tag_name": "cn-v99.0", "draft": false, "prerelease": true, "assets": []],
                ["tag_name": "mac-v88.0", "draft": false, "prerelease": false, "assets": []],
                ["tag_name": "cn-v1.0-beta", "draft": false, "prerelease": false, "assets": []],
                ["tag_name": tag, "draft": false, "prerelease": false, "assets": [file]],
                ["tag_name": "cn-v0.1.0", "draft": false, "prerelease": false, "assets": []],
            ]
            return try Release.latest(JSONSerialization.data(withJSONObject: entries))
        }
        precondition(Version("1.0") == Version("1.0.0") && Version("1.0.10")! > Version("1.0.9")!)
        precondition(Version("1.0.2")! > Version("1.0.1")! && Version("1.0.1")! > Version("1.0")!)
        precondition(Version("1.0/../../") == nil && Version("1..0") == nil)
        let index = zip.deletingPathExtension().appendingPathExtension("json")
        let published = try Release.latest(Data(contentsOf: index))
        let attached = try published.asset()
        precondition(published.tag_name == tag && attached.size == size && attached.digest == digest)
        let release = try feed(address, digest)
        precondition(release.tag_name == tag)
        reject("不能信任其他仓库") { _ = try feed(address.replacingOccurrences(of: "allonli", with: "other"), digest).asset() }
        reject("不能接受没有校验值的包") { _ = try feed(address, "").asset() }
        reject("不能接受损坏的压缩包") {
            let asset = try feed(address, "sha256:" + String(repeating: "0", count: 64)).asset()
            try unpack(zip, asset, to: folder)
        }
        let app = folder.appendingPathComponent(appName + ".app")
        precondition(!files.fileExists(atPath: app.path))
        try unpack(zip, release.asset(), to: folder)
        let installed = try AppInfo.read(app)
        precondition(installed.PoBCoreVersion == core)
        let old = AppInfo(CFBundleShortVersionString: "0.4.4", CFBundleVersion: "11", PoBCoreVersion: "0.27.0",
                          CFBundleExecutable: appName, CFBundleIdentifier: appID)
        try verify(app, label, old)
        if Version(label)! > Version("1.0")! {
            let first = AppInfo(CFBundleShortVersionString: "1.0", CFBundleVersion: "12", PoBCoreVersion: "0.28.0",
                                CFBundleExecutable: appName, CFBundleIdentifier: appID)
            try verify(app, label, first)
        }
        reject("拒绝重复安装") { try verify(app, label, installed) }
        reject("拒绝与清单版本不符的更新") { try verify(app, "1.1.123", old) }
        let previous = folder.appendingPathComponent("Previous.app")
        try files.createDirectory(at: previous, withIntermediateDirectories: false)
        try swap(app, previous)
        let swapped = try AppInfo.read(previous)
        precondition(swapped == installed)
        try swap(app, previous)
        try verify(app, label, old)
        let staging = folder.appendingPathComponent("incoming")
        try files.createDirectory(at: staging, withIntermediateDirectories: false)
        try Data("old".utf8).write(to: previous.appendingPathComponent("old"))
        try Data("new".utf8).write(to: staging.appendingPathComponent("new"))
        try park(staging, at: previous)
        precondition(files.fileExists(atPath: previous.appendingPathComponent("new").path))
        try park(previous, at: staging)
        precondition(files.fileExists(atPath: previous.appendingPathComponent("old").path))
        try Data("damaged".utf8).write(to: app.appendingPathComponent("Contents/Resources/cn/dictionary.tsv"))
        reject("拒绝签名破损的应用") { try verify(app, label, old) }
        print("正式渠道、版本排序、下载地址、摘要、签名、同卷替换和回退通过。")
        // 模态窗口关闭会打断 Swift 的默认异步主循环。用单独标记证明等待退出期间没有提前结束。
        Updater.run {
            _ = NSApplication.shared
            NSApp.setActivationPolicy(.accessory)
            NSApp.finishLaunching()
            let panel = NSAlert()
            panel.messageText = "测试双语版更新"
            let timer = Timer(timeInterval: 0.1, repeats: false) { _ in NSApp.stopModal(withCode: .OK) }
            RunLoop.main.add(timer, forMode: .modalPanel)
            precondition(panel.runModal() == .OK)
            for _ in 0..<6 { try! await Task.sleep(nanoseconds: 500_000_000) }
            try! Data().write(to: folder.appendingPathComponent("resumed"))
        }
    }
}
