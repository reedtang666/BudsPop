import AppKit
import CryptoKit
import Foundation

public enum AppLinks {
    public static let websiteURL = URL(string: "https://budspop.vercel.app/")!
    public static let githubURL = URL(string: "https://github.com/reedtang666/BudsPop")!
    public static let releasesURL = URL(string: "https://github.com/reedtang666/BudsPop/releases")!
    public static let issuesURL = URL(string: "https://github.com/reedtang666/BudsPop/issues")!
    public static let latestReleaseAPIURL = URL(string: "https://api.github.com/repos/reedtang666/BudsPop/releases/latest")!
}

/// 语义化版本号（支持 "v1.0.2" / "1.10.0" / "1.0.2-beta.1"）
public struct AppVersion: Comparable, Equatable, CustomStringConvertible, Sendable {
    public let major: Int
    public let minor: Int
    public let patch: Int
    public let prerelease: String?

    public var description: String {
        let base = "\(major).\(minor).\(patch)"
        if let pre = prerelease, !pre.isEmpty {
            return "\(base)-\(pre)"
        }
        return base
    }

    public init?(parsing raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let stripped = trimmed.hasPrefix("v") || trimmed.hasPrefix("V") ? String(trimmed.dropFirst()) : trimmed
        guard !stripped.isEmpty else { return nil }

        let parts = stripped.split(separator: "-", maxSplits: 1, omittingEmptySubsequences: false)
        let coreParts = parts[0].split(separator: ".").compactMap { Int($0) }
        guard !coreParts.isEmpty else { return nil }

        self.major = coreParts[0]
        self.minor = coreParts.count > 1 ? coreParts[1] : 0
        self.patch = coreParts.count > 2 ? coreParts[2] : 0
        self.prerelease = parts.count > 1 ? String(parts[1]) : nil
    }

    public static func < (lhs: AppVersion, rhs: AppVersion) -> Bool {
        if lhs.major != rhs.major { return lhs.major < rhs.major }
        if lhs.minor != rhs.minor { return lhs.minor < rhs.minor }
        if lhs.patch != rhs.patch { return lhs.patch < rhs.patch }
        // 正式版 > 预发布版
        switch (lhs.prerelease, rhs.prerelease) {
        case (nil, nil): return false
        case (nil, .some): return false
        case (.some, nil): return true
        case let (.some(a), .some(b)): return a < b
        }
    }
}

public struct ReleaseInfo: Equatable, Sendable {
    public let tagName: String
    public let version: AppVersion
    public let title: String
    public let notes: String
    public let htmlURL: URL
    public let dmgURL: URL?
    public let dmgName: String?
    public let dmgSizeBytes: Int64?
    public let sha256SumsURL: URL?

    public init(
        tagName: String,
        version: AppVersion,
        title: String,
        notes: String,
        htmlURL: URL,
        dmgURL: URL?,
        dmgName: String?,
        dmgSizeBytes: Int64?,
        sha256SumsURL: URL?
    ) {
        self.tagName = tagName
        self.version = version
        self.title = title
        self.notes = notes
        self.htmlURL = htmlURL
        self.dmgURL = dmgURL
        self.dmgName = dmgName
        self.dmgSizeBytes = dmgSizeBytes
        self.sha256SumsURL = sha256SumsURL
    }
}

public enum ReleaseParser {
    private struct GHReleaseDTO: Decodable {
        let tag_name: String
        let name: String?
        let body: String?
        let html_url: String
        let draft: Bool?
        let prerelease: Bool?
        let assets: [GHAssetDTO]?
    }

    private struct GHAssetDTO: Decodable {
        let name: String
        let browser_download_url: String
        let size: Int64?
    }

    /// 解析 GitHub `/releases/latest` JSON，优先挑选版本化 DMG 或 `BudsPop-macOS.dmg`
    public static func parseGitHubRelease(data: Data) throws -> ReleaseInfo {
        let dto = try JSONDecoder().decode(GHReleaseDTO.self, from: data)
        guard let ver = AppVersion(parsing: dto.tag_name) else {
            throw NSError(domain: "BudsPopUpdate", code: 1, userInfo: [NSLocalizedDescriptionKey: "无法解析版本号: \(dto.tag_name)"])
        }
        guard let htmlURL = URL(string: dto.html_url) else {
            throw NSError(domain: "BudsPopUpdate", code: 2, userInfo: [NSLocalizedDescriptionKey: "无效的 Release 地址"])
        }

        let assets = dto.assets ?? []
        let dmgAssets = assets.filter { $0.name.lowercased().hasSuffix(".dmg") }
        // 优先匹配带版本号的 DMG（如 BudsPop-1.0.2-macOS.dmg），其次 BudsPop-macOS.dmg
        let chosenDMG = dmgAssets.first(where: { $0.name.contains(ver.description) })
            ?? dmgAssets.first(where: { $0.name.lowercased() == "budspop-macos.dmg" })
            ?? dmgAssets.first

        let shaAsset = assets.first(where: { $0.name.uppercased().contains("SHA256") })

        return ReleaseInfo(
            tagName: dto.tag_name,
            version: ver,
            title: (dto.name?.isEmpty == false ? dto.name! : "BudsPop \(dto.tag_name)"),
            notes: dto.body ?? "",
            htmlURL: htmlURL,
            dmgURL: chosenDMG.flatMap { URL(string: $0.browser_download_url) },
            dmgName: chosenDMG?.name,
            dmgSizeBytes: chosenDMG?.size,
            sha256SumsURL: shaAsset.flatMap { URL(string: $0.browser_download_url) }
        )
    }

    /// 从 SHA256SUMS.txt 中提取对应文件名的预期 SHA-256 十六进制串
    public static func expectedSHA256(in sumsText: String, fileName: String) -> String? {
        for rawLine in sumsText.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { continue }
            let parts = line.split(whereSeparator: { $0 == " " || $0 == "\t" })
            guard parts.count >= 2 else { continue }
            let hash = String(parts[0]).lowercased()
            let name = String(parts.last!).trimmingCharacters(in: CharacterSet(charactersIn: "*"))
            if name == fileName && hash.count == 64 {
                return hash
            }
        }
        return nil
    }

    /// 提取更新日志中的中文段落（如为双语日志则优先展示中文，否则返回完整日志）
    public static func localizedNotes(from rawMarkdown: String) -> String {
        let normalized = rawMarkdown.replacingOccurrences(of: "\r\n", with: "\n")
        if let range = normalized.range(of: "### 中文") {
            let zhPart = String(normalized[range.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
            if !zhPart.isEmpty {
                return zhPart
            }
        }
        return normalized.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

public enum UpdatePhase: Equatable, Sendable {
    case idle
    case checking
    case upToDate(current: String)
    case available(ReleaseInfo)
    case downloading(ReleaseInfo, progress: Double, receivedBytes: Int64, totalBytes: Int64)
    case readyToInstall(ReleaseInfo, localDMGPath: String)
    case installing
    case failed(String)
}

@MainActor
public final class UpdateManager: ObservableObject {
    @Published public private(set) var phase: UpdatePhase = .idle
    @Published public private(set) var availableRelease: ReleaseInfo?
    @Published public var autoDownloadAndInstall: Bool {
        didSet {
            UserDefaults.standard.set(autoDownloadAndInstall, forKey: Keys.autoDownloadAndInstall)
        }
    }
    @Published public private(set) var pendingInstallDMGPath: String?

    public var onShouldPresentUpdateWindow: (() -> Void)?

    public let currentVersionString: String
    public let currentBuildString: String
    private let currentVersion: AppVersion

    private var backgroundTask: Task<Void, Never>?
    private var activeDownloadTask: Task<Void, Never>?

    private enum Keys {
        static let autoDownloadAndInstall = "update.autoDownloadAndInstall"
        static let skippedVersion = "update.skippedVersion"
    }

    public init() {
        let info = Bundle.main.infoDictionary
        let verStr = (info?["CFBundleShortVersionString"] as? String) ?? "1.0.3"
        let buildStr = (info?["CFBundleVersion"] as? String) ?? "4"
        self.currentVersionString = verStr
        self.currentBuildString = buildStr
        self.currentVersion = AppVersion(parsing: verStr) ?? AppVersion(parsing: "1.0.3")!
        self.autoDownloadAndInstall = UserDefaults.standard.object(forKey: Keys.autoDownloadAndInstall) as? Bool ?? false
    }

    public var hasUpdateBadge: Bool {
        availableRelease != nil
    }

    public func startBackgroundChecks() {
        backgroundTask?.cancel()
        backgroundTask = Task { [weak self] in
            // 启动后延迟 12 秒做首次静默检查，避免影响冷启动
            try? await Task.sleep(for: .seconds(12))
            while !Task.isCancelled {
                guard let self else { return }
                await self.checkForUpdates(interactive: false)
                // 每 24 小时检查一次
                try? await Task.sleep(for: .seconds(24 * 3600))
            }
        }
    }

    public func stopBackgroundChecks() {
        backgroundTask?.cancel()
        activeDownloadTask?.cancel()
    }

    public func checkForUpdates(interactive: Bool) async {
        if case .downloading = phase {
            if interactive { onShouldPresentUpdateWindow?() }
            return
        }
        if case .readyToInstall = phase {
            if interactive { onShouldPresentUpdateWindow?() }
            return
        }

        if interactive {
            phase = .checking
            onShouldPresentUpdateWindow?()
        }

        var req = URLRequest(url: AppLinks.latestReleaseAPIURL)
        req.timeoutInterval = 15
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue("BudsPop/\(currentVersionString)", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await URLSession.shared.data(for: req)
            guard let http = response as? HTTPURLResponse else {
                throw NSError(domain: "BudsPopUpdate", code: -1, userInfo: [NSLocalizedDescriptionKey: "无效的网络响应"])
            }
            guard (200 ... 299).contains(http.statusCode) else {
                throw NSError(domain: "BudsPopUpdate", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: "GitHub 接口返回 HTTP \(http.statusCode)"])
            }

            let release = try ReleaseParser.parseGitHubRelease(data: data)

            guard release.version > currentVersion else {
                availableRelease = nil
                if interactive {
                    phase = .upToDate(current: currentVersionString)
                } else {
                    phase = .idle
                }
                return
            }

            let skipped = UserDefaults.standard.string(forKey: Keys.skippedVersion)
            if !interactive && skipped == release.version.description {
                return
            }

            availableRelease = release

            // 如果之前已下载过同版本 DMG，直接就绪
            if let cached = cachedDMGURL(for: release), FileManager.default.fileExists(atPath: cached.path) {
                phase = .readyToInstall(release, localDMGPath: cached.path)
                onShouldPresentUpdateWindow?()
                return
            }

            phase = .available(release)

            if autoDownloadAndInstall, release.dmgURL != nil {
                startDownload(release: release, presentWhenReady: true)
            } else if interactive {
                onShouldPresentUpdateWindow?()
            } else {
                onShouldPresentUpdateWindow?()
            }
        } catch {
            if interactive {
                phase = .failed("检查更新失败：\(error.localizedDescription)")
            }
        }
    }

    public func startDownload(release: ReleaseInfo, presentWhenReady: Bool = false) {
        guard let dmgURL = release.dmgURL else {
            NSWorkspace.shared.open(release.htmlURL)
            return
        }

        activeDownloadTask?.cancel()
        phase = .downloading(release, progress: 0, receivedBytes: 0, totalBytes: release.dmgSizeBytes ?? 0)

        activeDownloadTask = Task { [weak self] in
            guard let self else { return }
            do {
                let targetURL = try self.prepareDownloadURL(for: release)
                let tmpURL = targetURL.appendingPathExtension("part")
                try? FileManager.default.removeItem(at: tmpURL)

                var req = URLRequest(url: dmgURL)
                req.timeoutInterval = 120
                req.setValue("BudsPop/\(self.currentVersionString)", forHTTPHeaderField: "User-Agent")

                let fallbackTotal = release.dmgSizeBytes ?? 0
                try await Self.downloadFileWithProgress(
                    request: req,
                    destinationURL: tmpURL,
                    fallbackTotalBytes: fallbackTotal,
                    onProgress: { [weak self] received, total in
                        Task { @MainActor [weak self] in
                            guard let self else { return }
                            let denom = max(total, fallbackTotal)
                            let pct = denom > 0 ? min(1.0, Double(received) / Double(denom)) : 0
                            self.phase = .downloading(
                                release,
                                progress: pct,
                                receivedBytes: received,
                                totalBytes: denom
                            )
                        }
                    }
                )
                try Task.checkCancellation()

                // 若 Release 附带 SHA256SUMS.txt，则做完整性校验（后台 64KB 流式哈希）
                if let shaURL = release.sha256SumsURL, let fileName = release.dmgName {
                    let digest = try await Task.detached(priority: .userInitiated) {
                        try Self.sha256Hex(of: tmpURL)
                    }.value
                    if let (shaData, shaResp) = try? await URLSession.shared.data(from: shaURL),
                       let shaHTTP = shaResp as? HTTPURLResponse,
                       (200 ... 299).contains(shaHTTP.statusCode),
                       let sumsText = String(data: shaData, encoding: .utf8),
                       let expectedHash = ReleaseParser.expectedSHA256(in: sumsText, fileName: fileName)
                    {
                        if digest.lowercased() != expectedHash.lowercased() {
                            try? FileManager.default.removeItem(at: tmpURL)
                            throw NSError(domain: "BudsPopUpdate", code: -3, userInfo: [NSLocalizedDescriptionKey: "安装包 SHA-256 校验失败，已中止安装"])
                        }
                    }
                }

                try? FileManager.default.removeItem(at: targetURL)
                try FileManager.default.moveItem(at: tmpURL, to: targetURL)

                self.phase = .readyToInstall(release, localDMGPath: targetURL.path)
                if presentWhenReady {
                    self.onShouldPresentUpdateWindow?()
                }
            } catch is CancellationError {
                self.phase = .available(release)
            } catch {
                self.phase = .failed("下载更新失败：\(error.localizedDescription)")
            }
        }
    }

    /// 基于原生 URLSessionDownloadTask 的大块落盘下载（避免 @MainActor 上逐字节 AsyncBytes 调度开销）
    private nonisolated static func downloadFileWithProgress(
        request: URLRequest,
        destinationURL: URL,
        fallbackTotalBytes: Int64,
        onProgress: @escaping @Sendable (Int64, Int64) -> Void
    ) async throws {
        final class Delegate: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
            let destinationURL: URL
            let fallbackTotalBytes: Int64
            let onProgress: @Sendable (Int64, Int64) -> Void
            private let lock = NSLock()
            private var continuation: CheckedContinuation<Void, Error>?
            private var lastReport = Date.distantPast
            private var movedSuccessfully = false

            init(
                destinationURL: URL,
                fallbackTotalBytes: Int64,
                onProgress: @escaping @Sendable (Int64, Int64) -> Void
            ) {
                self.destinationURL = destinationURL
                self.fallbackTotalBytes = fallbackTotalBytes
                self.onProgress = onProgress
            }

            func attach(_ cont: CheckedContinuation<Void, Error>) {
                lock.lock()
                continuation = cont
                lock.unlock()
            }

            private func finish(_ result: Result<Void, Error>) {
                lock.lock()
                let cont = continuation
                continuation = nil
                lock.unlock()
                cont?.resume(with: result)
            }

            func urlSession(
                _ session: URLSession,
                downloadTask: URLSessionDownloadTask,
                didWriteData bytesWritten: Int64,
                totalBytesWritten: Int64,
                totalBytesExpectedToWrite: Int64
            ) {
                let now = Date()
                let expected = totalBytesExpectedToWrite > 0 ? totalBytesExpectedToWrite : fallbackTotalBytes
                let shouldReport = (now.timeIntervalSince(lastReport) >= 0.08) || (expected > 0 && totalBytesWritten >= expected)
                if shouldReport {
                    lastReport = now
                    onProgress(totalBytesWritten, expected)
                }
            }

            func urlSession(
                _ session: URLSession,
                downloadTask: URLSessionDownloadTask,
                didFinishDownloadingTo location: URL
            ) {
                if let http = downloadTask.response as? HTTPURLResponse,
                   !(200 ... 299).contains(http.statusCode)
                {
                    finish(.failure(NSError(
                        domain: "BudsPopUpdate",
                        code: http.statusCode,
                        userInfo: [NSLocalizedDescriptionKey: "下载安装包失败 (HTTP \(http.statusCode))"]
                    )))
                    return
                }
                do {
                    try? FileManager.default.removeItem(at: destinationURL)
                    try FileManager.default.moveItem(at: location, to: destinationURL)
                    movedSuccessfully = true
                    let expected = max(downloadTask.countOfBytesExpectedToReceive, fallbackTotalBytes)
                    let finalBytes = max(downloadTask.countOfBytesReceived, expected)
                    onProgress(finalBytes, max(expected, finalBytes))
                    finish(.success(()))
                } catch {
                    finish(.failure(error))
                }
            }

            func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
                if let error {
                    let nsErr = error as NSError
                    if nsErr.domain == NSURLErrorDomain && nsErr.code == NSURLErrorCancelled {
                        finish(.failure(CancellationError()))
                    } else {
                        finish(.failure(error))
                    }
                } else if !movedSuccessfully {
                    finish(.failure(NSError(
                        domain: "BudsPopUpdate",
                        code: -2,
                        userInfo: [NSLocalizedDescriptionKey: "下载安装包未完成"]
                    )))
                }
                session.finishTasksAndInvalidate()
            }
        }

        let delegate = Delegate(
            destinationURL: destinationURL,
            fallbackTotalBytes: fallbackTotalBytes,
            onProgress: onProgress
        )
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 300
        let session = URLSession(configuration: config, delegate: delegate, delegateQueue: nil)
        let task = session.downloadTask(with: request)

        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
                delegate.attach(cont)
                task.resume()
            }
        } onCancel: {
            task.cancel()
            session.invalidateAndCancel()
        }
    }

    private nonisolated static func sha256Hex(of fileURL: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: fileURL)
        defer { try? handle.close() }
        var hasher = SHA256()
        while true {
            let chunk = try handle.read(upToCount: 64 * 1024) ?? Data()
            if chunk.isEmpty { break }
            hasher.update(data: chunk)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    public func skipCurrentAvailableVersion() {
        if let ver = availableRelease?.version.description {
            UserDefaults.standard.set(ver, forKey: Keys.skippedVersion)
        }
        availableRelease = nil
        phase = .idle
    }

    public func scheduleInstallOnQuit(dmgPath: String) {
        pendingInstallDMGPath = dmgPath
    }

    public func installAndRelaunch(dmgPath: String) {
        pendingInstallDMGPath = nil
        phase = .installing
        let launched = launchSelfUpdateScript(dmgPath: dmgPath, relaunchAfter: true)
        if launched {
            NSApp.terminate(nil)
        } else {
            // 非标准 .app 目录（如开发环境直接跑二进制），优雅降级为打开 DMG
            NSWorkspace.shared.open(URL(fileURLWithPath: dmgPath))
            phase = .idle
        }
    }

    public func performPendingInstallOnQuitIfNeeded() {
        guard let dmgPath = pendingInstallDMGPath,
              FileManager.default.fileExists(atPath: dmgPath)
        else { return }
        _ = launchSelfUpdateScript(dmgPath: dmgPath, relaunchAfter: false)
    }

    private func cachedDMGURL(for release: ReleaseInfo) -> URL? {
        guard let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else {
            return nil
        }
        let dir = caches.appendingPathComponent("BudsPop/Updates", isDirectory: true)
        return dir.appendingPathComponent("BudsPop-\(release.version.description)-macOS.dmg")
    }

    private func prepareDownloadURL(for release: ReleaseInfo) throws -> URL {
        guard let url = cachedDMGURL(for: release) else {
            throw NSError(domain: "BudsPopUpdate", code: -4, userInfo: [NSLocalizedDescriptionKey: "无法定位本地缓存目录"])
        }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        return url
    }

    /// 挂载 DMG 并在当前进程退出后以独立 shell 进程平滑替换 .app（含去隔离与自动重启）
    private func launchSelfUpdateScript(dmgPath: String, relaunchAfter: Bool) -> Bool {
        let appURL = Bundle.main.bundleURL
        guard appURL.pathExtension == "app" else { return false }
        let parentDir = appURL.deletingLastPathComponent()
        guard FileManager.default.isWritableFile(atPath: parentDir.path) else { return false }

        let pid = ProcessInfo.processInfo.processIdentifier
        let mountPoint = FileManager.default.temporaryDirectory
            .appendingPathComponent("BudsPopUpdate-\(UUID().uuidString)")
            .path

        func shQuote(_ s: String) -> String {
            "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'"
        }

        let relaunchCmd = relaunchAfter ? "open -n \(shQuote(appURL.path))" : ":"
        let script = """
        #!/bin/sh
        PID=\(pid)
        while kill -0 "$PID" 2>/dev/null; do
            sleep 0.2
        done
        mkdir -p \(shQuote(mountPoint))
        if hdiutil attach -nobrowse -quiet -mountpoint \(shQuote(mountPoint)) \(shQuote(dmgPath)); then
            SRC_APP=\(shQuote(mountPoint))/BudsPop.app
            if [ -d "$SRC_APP" ]; then
                BACKUP=\(shQuote(appURL.path)).bak
                rm -rf "$BACKUP"
                mv \(shQuote(appURL.path)) "$BACKUP" 2>/dev/null || true
                if ditto "$SRC_APP" \(shQuote(appURL.path)); then
                    xattr -cr \(shQuote(appURL.path)) 2>/dev/null || true
                    rm -rf "$BACKUP"
                else
                    rm -rf \(shQuote(appURL.path))
                    mv "$BACKUP" \(shQuote(appURL.path)) 2>/dev/null || true
                fi
            fi
            hdiutil detach -quiet \(shQuote(mountPoint)) 2>/dev/null || true
            rmdir \(shQuote(mountPoint)) 2>/dev/null || true
        fi
        \(relaunchCmd)
        """

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", script]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            return true
        } catch {
            return false
        }
    }
}
