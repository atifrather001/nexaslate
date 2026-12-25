import AppKit
import CryptoKit
import SwiftUI

/// Check for Updates: one click finds the newest GitHub release, downloads its disk image into Downloads,
/// checks it against the SHA-256 GitHub publishes for it, and opens it. The user finishes the install.
/// Nothing runs on its own: the network is only used after a click.
@MainActor
final class Updater: ObservableObject {
    enum Status: Equatable {
        case idle
        case checking
        case current
        case downloading(version: String, received: Int64, total: Int64)
        case ready(version: String, opened: Bool)
        case failed(String)
    }

    /// A problem whose message is shown to the user as it is.
    struct Problem: Error { let message: String }

    @Published private(set) var status = Status.idle
    private(set) var task: Task<Void, Never>?

    private let currentVersion: String
    private let downloads: URL
    private let session: URLSession
    private let open: (URL) -> Bool

    static let repository = "https://github.com/atifrather001/nexaslate"
    static let latest = URL(string: "https://api.github.com/repos/atifrather001/nexaslate/releases/latest")!

    init(currentVersion: String = AboutNexaslate.version,
         downloads: URL = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0],
         configuration: URLSessionConfiguration = .ephemeral,
         open: @escaping (URL) -> Bool = { NSWorkspace.shared.open($0) }) {
        self.currentVersion = currentVersion
        self.downloads = downloads
        self.open = open
        configuration.timeoutIntervalForRequest = 60 // give up when nothing arrives for this long
        session = URLSession(configuration: configuration)
    }

    var isBusy: Bool {
        switch status {
        case .checking, .downloading: return true
        default: return false
        }
    }

    func run() {
        guard !isBusy else { return }
        status = .checking
        task = Task {
            do {
                let result = try await update()
                if !Task.isCancelled { status = result }
            } catch {
                if !Task.isCancelled { status = .failed(Self.message(for: error)) }
            }
        }
    }

    func cancel() {
        guard isBusy else { return }
        task?.cancel()
        status = .idle
    }

    // MARK: Steps

    private func update() async throws -> Status {
        let (data, response) = try await session.data(from: Self.latest)
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        if code == 403 || code == 429 {
            throw Problem(message: "GitHub is limiting requests from your network. Try again in an hour.")
        }
        guard code == 200 else {
            throw Problem(message: "GitHub couldn't be checked (error \(code)). Try again later.")
        }
        guard let release = try? JSONDecoder().decode(Release.self, from: data),
              let numbers = Self.parse(release.tag_name) else {
            throw Problem(message: "GitHub's answer couldn't be read. Try again later.")
        }
        let version = numbers.map(String.init).joined(separator: ".")
        guard Self.isNewer(version, than: currentVersion) else { return .current }

        let name = "Nexaslate-\(version).dmg"
        guard let asset = release.assets.first(where: { $0.name == name && $0.state != "starter" }) else {
            throw Problem(message: "Nexaslate \(version) is out, but its installer isn't available yet. Try again later.")
        }
        guard let digest = asset.sha256, let url = URL(string: asset.browser_download_url),
              asset.browser_download_url.lowercased().hasPrefix(Self.repository + "/releases/download/") else {
            throw Problem(message: "The \(version) installer couldn't be verified, so it wasn't downloaded.")
        }
        let file = try await fetch(url, name: name, digest: digest, version: version, size: asset.size)
        try Task.checkCancellation()
        let opened = open(file)
        if !opened { NSWorkspace.shared.activateFileViewerSelecting([file]) }
        return .ready(version: version, opened: opened)
    }

    private func fetch(_ url: URL, name: String, digest: String, version: String, size: Int64) async throws -> URL {
        // Already downloaded earlier? Use it. A different file with that name is left alone.
        let base = (name as NSString).deletingPathExtension
        var file = downloads.appendingPathComponent(name)
        var number = 2
        while FileManager.default.fileExists(atPath: file.path) {
            if (try? await Self.sha256(of: file)) == digest { return file }
            file = downloads.appendingPathComponent("\(base) (\(number)).dmg")
            number += 1
        }

        status = .downloading(version: version, received: 0, total: size)
        let download = Download { [weak self] received in
            Task { @MainActor in
                // A late report must not replace what came after it.
                if let self, case .downloading = self.status {
                    self.status = .downloading(version: version, received: received, total: size)
                }
            }
        }
        let (temporary, code) = try await download.start(url, configuration: session.configuration)
        defer { try? FileManager.default.removeItem(at: temporary) }
        guard code == 200 else { throw Problem(message: "The download failed (error \(code)). Try again later.") }
        guard try await Self.sha256(of: temporary) == digest else {
            throw Problem(message: "The download was damaged, so it was deleted. Try again.")
        }
        try Task.checkCancellation()
        try FileManager.default.moveItem(at: temporary, to: file)
        // The system's temporary files are private to this user; a normal download isn't.
        try? FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: file.path)
        return file
    }

    // MARK: Helpers

    struct Release: Decodable {
        struct Asset: Decodable {
            let name: String
            let state: String?
            let size: Int64
            let digest: String?
            let browser_download_url: String

            var sha256: String? {
                guard let digest = digest?.lowercased(), digest.hasPrefix("sha256:") else { return nil }
                let hex = String(digest.dropFirst(7))
                return hex.count == 64 && hex.allSatisfy(\.isHexDigit) ? hex : nil
            }
        }
        let tag_name: String
        let assets: [Asset]
    }

    nonisolated static func parse(_ version: String) -> [Int]? {
        let parts = version.drop { $0 == "v" }.split(separator: ".", omittingEmptySubsequences: false).map { Int($0) }
        return parts.count == 3 && !parts.contains(nil) ? parts.compactMap { $0 } : nil
    }

    nonisolated static func isNewer(_ candidate: String, than current: String) -> Bool {
        guard let a = parse(candidate), let b = parse(current) else { return false }
        return b.lexicographicallyPrecedes(a)
    }

    nonisolated static func sha256(of file: URL) async throws -> String {
        try await Task.detached {
            let handle = try FileHandle(forReadingFrom: file)
            defer { try? handle.close() }
            var hash = SHA256()
            while let data = try handle.read(upToCount: 1 << 20), !data.isEmpty { hash.update(data: data) }
            return hash.finalize().map { String(format: "%02x", $0) }.joined()
        }.value
    }

    nonisolated static func message(for error: Error) -> String {
        if let problem = error as? Problem { return problem.message }
        let code = (error as NSError).code
        let domain = (error as NSError).domain
        if domain == NSCocoaErrorDomain && code == NSFileWriteOutOfSpaceError
            || domain == NSPOSIXErrorDomain && code == Int(ENOSPC) {
            return "There isn't enough free disk space for the download."
        }
        if domain == NSCocoaErrorDomain { return "Nexaslate can't save to your Downloads folder." }
        if domain == NSURLErrorDomain { return "Couldn't reach GitHub. Check your internet connection and try again." }
        return "The update didn't work. Try again later."
    }
}

/// One file download that reports its progress.
private final class Download: NSObject, URLSessionDownloadDelegate {
    private let progress: (Int64) -> Void
    private var continuation: CheckedContinuation<(URL, Int), Error>?
    private var result: Result<(URL, Int), Error>?
    private var reported = Date.distantPast

    init(progress: @escaping (Int64) -> Void) { self.progress = progress }

    func start(_ url: URL, configuration: URLSessionConfiguration) async throws -> (URL, Int) {
        let session = URLSession(configuration: configuration, delegate: self, delegateQueue: nil)
        let task = session.downloadTask(with: url)
        defer { session.finishTasksAndInvalidate() }
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation {
                continuation = $0
                task.resume()
            }
        } onCancel: { task.cancel() }
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64,
                    totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        guard Date().timeIntervalSince(reported) > 0.1 else { return }
        reported = Date()
        progress(totalBytesWritten)
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        // The system deletes its file when this returns, so keep it under another name.
        let kept = FileManager.default.temporaryDirectory.appendingPathComponent("Nexaslate-update-\(UUID().uuidString)")
        result = Result {
            try FileManager.default.moveItem(at: location, to: kept)
            return (kept, (downloadTask.response as? HTTPURLResponse)?.statusCode ?? 0)
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        continuation?.resume(with: error.map { .failure($0) } ?? result ?? .failure(URLError(.unknown)))
        continuation = nil
    }
}

// MARK: Window

/// The update check's own small window. Closing it stops a check or download.
@MainActor
final class UpdateWindow: NSObject, NSWindowDelegate {
    static let shared = UpdateWindow()

    let updater: Updater
    private(set) var window: NSWindow?

    init(updater: Updater? = nil) { self.updater = updater ?? Updater() }

    func check() {
        updater.run()
        if window == nil {
            let window = NSWindow(contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: false)
            window.title = "Check for Updates"
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.contentView = NSHostingView(rootView: UpdateView(updater: updater) { [weak window] in window?.close() })
            window.setContentSize(UpdateView.size)
            window.center()
            self.window = window
        }
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func windowWillClose(_ notification: Notification) { updater.cancel() }
}

struct UpdateView: View {
    static let size = NSSize(width: 440, height: 160)

    @ObservedObject var updater: Updater
    let close: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 18) {
            Image(nsImage: NSApp.applicationIconImage ?? NSImage())
                .resizable()
                .frame(width: 56, height: 56)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(Self.title(updater.status)).font(.system(size: 15, weight: .bold))
                Text(Self.text(updater.status))
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                progress.padding(.top, 6)
                Spacer(minLength: 0)
                HStack {
                    Spacer()
                    buttons
                }
            }
        }
        .padding(20)
        .frame(width: Self.size.width, height: Self.size.height)
    }

    @ViewBuilder private var progress: some View {
        switch updater.status {
        case .checking: ProgressView().progressViewStyle(.linear)
        case .downloading(_, let received, let total):
            ProgressView(value: Double(min(received, total)), total: Double(max(total, 1)))
                .accessibilityLabel("Download progress")
        default: EmptyView()
        }
    }

    @ViewBuilder private var buttons: some View {
        switch updater.status {
        case .checking, .downloading:
            Button("Cancel", action: close).keyboardShortcut(.cancelAction)
        case .ready:
            Button("Later", action: close).keyboardShortcut(.cancelAction)
            Button("Quit Nexaslate") {
                close()
                NSApp.terminate(nil) // asks about unsaved files first
            }.keyboardShortcut(.defaultAction)
        case .failed:
            Button("Close", action: close).keyboardShortcut(.cancelAction)
            Button("Try Again") { updater.run() }.keyboardShortcut(.defaultAction)
        case .idle, .current:
            Button("OK", action: close).keyboardShortcut(.defaultAction)
        }
    }

    static func title(_ status: Updater.Status) -> String {
        switch status {
        case .idle: return "Check for Updates"
        case .checking: return "Checking for updates…"
        case .current: return "You're up to date"
        case .downloading: return "A new version is available"
        case .ready(let version, _): return "Nexaslate \(version) is ready to install"
        case .failed: return "The update didn't finish"
        }
    }

    static func text(_ status: Updater.Status) -> String {
        switch status {
        case .idle, .checking: return ""
        case .current: return "Nexaslate \(AboutNexaslate.version) is the newest version."
        case .downloading(let version, let received, let total):
            let mb = { (bytes: Int64) in String(format: "%.1f", Double(bytes) / 1e6) }
            return "Downloading Nexaslate \(version): \(mb(received)) of \(mb(total)) MB"
        case .ready(let version, let opened):
            return "Nexaslate \(version) is downloaded. " + (opened
                ? "Quit Nexaslate, then drag the new one into Applications and choose Replace."
                : "It's in your Downloads folder. Quit Nexaslate, then open it from there.")
        case .failed(let message): return message
        }
    }
}
