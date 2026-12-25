import AppKit
import CryptoKit
import SwiftUI
import XCTest
@testable import NotepadPlusPlusMac

/// Check for Updates against a made-up GitHub.
@MainActor
final class UpdaterTests: XCTestCase {
    /// Answers every request from `pages`, so no test touches the network.
    final class FakeGitHub: URLProtocol {
        nonisolated(unsafe) static var pages: [String: (Int, Data)] = [:]
        nonisolated(unsafe) static var downloads = 0
        nonisolated(unsafe) static var offline = false

        override class func canInit(with request: URLRequest) -> Bool { true }
        override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
        override func stopLoading() {}
        override func startLoading() {
            let url = request.url!
            if Self.offline {
                client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
                return
            }
            if url.path.contains("/releases/download/") { Self.downloads += 1 }
            let (code, data) = Self.pages[url.absoluteString] ?? (404, Data())
            client?.urlProtocol(self, didReceive: HTTPURLResponse(url: url, statusCode: code, httpVersion: nil, headerFields: nil)!,
                                cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        }
    }

    private let image = "Nexaslate-9.0.0.dmg"
    private let body = Data(repeating: 7, count: 300_000)
    private var folder: URL!
    private var opened: [String] = []

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("updater-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        FakeGitHub.downloads = 0
        FakeGitHub.offline = false
        publish()
    }

    override func tearDown() async throws { try? FileManager.default.removeItem(at: folder) }

    private func publish(tag: String = "v9.0.0", file: String? = nil, digest: String? = "", url: String? = nil,
                         code: Int = 200, served: Data? = nil) {
        // GitHub spells the repository NexaSlate in its own links.
        let link = url ?? "https://github.com/atifrather001/NexaSlate/releases/download/v9.0.0/\(image)"
        let real = "sha256:" + SHA256.hash(data: body).map { String(format: "%02x", $0) }.joined()
        var asset: [String: Any] = ["name": file ?? image, "state": "uploaded", "size": body.count, "browser_download_url": link]
        if let digest { asset["digest"] = digest.isEmpty ? real : digest }
        let release = try! JSONSerialization.data(withJSONObject: ["tag_name": tag, "assets": [asset]])
        FakeGitHub.pages = [Updater.latest.absoluteString: (200, release), link: (code, served ?? body)]
    }

    private func makeUpdater() -> Updater {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [FakeGitHub.self]
        return Updater(currentVersion: "1.4.0", downloads: folder, configuration: configuration) { [weak self] in
            self?.opened.append($0.lastPathComponent)
            return true
        }
    }

    private func check() async -> Updater.Status {
        let updater = makeUpdater()
        updater.run()
        await updater.task?.value
        return updater.status
    }

    private var files: [String] { try! FileManager.default.contentsOfDirectory(atPath: folder.path).sorted() }

    func testVersions() {
        XCTAssertTrue(Updater.isNewer("1.10.0", than: "1.9.9"))
        XCTAssertTrue(Updater.isNewer("v2.0.0", than: "1.99.0"))
        for other in ["1.4.0", "1.3.9", "junk", "2.0", "2.0.0-beta"] { XCTAssertFalse(Updater.isNewer(other, than: "1.4.0")) }
        XCTAssertFalse(Updater.isNewer("2.0.0", than: "development"))
    }

    func testDownloadsChecksAndOpensThenReusesTheFile() async throws {
        let first = await check()
        XCTAssertEqual(first, .ready(version: "9.0.0", opened: true))
        XCTAssertEqual(files, [image])
        XCTAssertEqual(try Data(contentsOf: folder.appendingPathComponent(image)), body)
        let second = await check()
        XCTAssertEqual(second, .ready(version: "9.0.0", opened: true))
        XCTAssertEqual(files, [image])
        XCTAssertEqual(opened, [image, image])
        XCTAssertEqual(FakeGitHub.downloads, 1)
    }

    func testAnotherFileWithTheSameNameIsKept() async throws {
        let mine = folder.appendingPathComponent(image)
        try Data("mine".utf8).write(to: mine)
        _ = await check()
        XCTAssertEqual(try Data(contentsOf: mine), Data("mine".utf8))
        XCTAssertEqual(opened, ["Nexaslate-9.0.0 (2).dmg"])
    }

    func testUpToDate() async {
        publish(tag: "v1.4.0")
        let status = await check()
        XCTAssertEqual(status, .current)
        XCTAssertEqual(files, [])
    }

    func testNothingUnverifiedIsKeptOrOpened() async {
        let cases: [(String, () -> Void)] = [
            ("damaged", { self.publish(served: Data(repeating: 1, count: 300_000)) }),
            ("verified", { self.publish(digest: nil) }),
            ("verified", { self.publish(digest: "sha256:123") }),
            ("verified", { self.publish(url: "https://example.com/\(self.image)") }),
            ("isn't available yet", { self.publish(file: "other.zip") }),
            ("error 404", { self.publish(code: 404) }),
            ("couldn't be read", { self.publish(tag: "nightly") }),
            ("internet connection", { FakeGitHub.offline = true }),
        ]
        for (expected, prepare) in cases {
            prepare()
            let status = await check()
            guard case .failed(let message) = status else { XCTFail("\(expected): \(status)"); continue }
            XCTAssertTrue(message.contains(expected), message)
            XCTAssertEqual(files, [])
            XCTAssertEqual(opened, [])
        }
    }

    func testClosingTheWindowStopsTheCheck() async {
        _ = NSApplication.shared
        let updates = UpdateWindow(updater: makeUpdater())
        updates.check()
        XCTAssertTrue(updates.updater.isBusy)
        XCTAssertEqual(updates.window?.title, "Check for Updates")
        updates.window?.close()
        XCTAssertEqual(updates.updater.status, .idle)
        await updates.updater.task?.value
        XCTAssertEqual(updates.updater.status, .idle)
        XCTAssertEqual(files, [])
        XCTAssertEqual(opened, [])
    }

    func testMenuItemOpensTheUpdateWindowNotAbout() {
        let menu = MainMenu.make(target: AppDelegate(store: nil))
        let items = menu.items.compactMap(\.submenu).flatMap(\.items).filter { $0.title == "Check for Updates…" }
        XCTAssertEqual(items.count, 2)
        for item in items { XCTAssertEqual(item.action, #selector(AppDelegate.checkForUpdates)) }
    }
}
