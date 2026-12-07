import Foundation
import XCTest
import WallpaperCore
@testable import DayGhibli

@MainActor
final class SaveToDesktopTests: XCTestCase {
    func testSaveCopiesTheDisplayedWallpaperAndReplacesInsteadOfDuplicating() async throws {
        let fixture = try SaveFixture()
        defer { fixture.cleanUp() }
        let desktop = SaveDesktop(displayIDs: [11])
        let model = fixture.model(desktop: desktop)
        await model.changeNow()
        let source = try XCTUnwrap(model.currentWallpaperSources.first)
        let image = try XCTUnwrap(model.current)

        let saved = model.saveCurrentToDesktop()

        XCTAssertEqual(saved.map(\.lastPathComponent), [image.url.lastPathComponent])
        XCTAssertEqual(saved.first?.deletingLastPathComponent().standardizedFileURL,
                       fixture.desktop.standardizedFileURL)
        XCTAssertEqual(try Data(contentsOf: saved[0]), try Data(contentsOf: source.file))
        XCTAssertNil(model.errorMessage)

        _ = model.saveCurrentToDesktop()

        XCTAssertEqual(try fixture.desktopContents(), [image.url.lastPathComponent])
        XCTAssertNil(model.errorMessage)
    }

    func testSaveWithoutADisplayedWallpaperReportsAnErrorAndWritesNothing() throws {
        let fixture = try SaveFixture()
        defer { fixture.cleanUp() }
        let model = fixture.model(desktop: SaveDesktop(displayIDs: [11]))

        XCTAssertTrue(model.saveCurrentToDesktop().isEmpty)

        XCTAssertNotNil(model.errorMessage)
        XCTAssertTrue(try fixture.desktopContents().isEmpty)
    }

    func testIndependentWallpapersSaveOneFilePerDisplay() async throws {
        let fixture = try SaveFixture()
        defer { fixture.cleanUp() }
        let desktop = SaveDesktop(displayIDs: [11, 22])
        let model = fixture.model(desktop: desktop)
        model.differentWallpapers = true
        await model.changeNow()
        let sources = model.currentWallpaperSources
        XCTAssertEqual(sources.count, 2)
        XCTAssertNotEqual(sources[0].image, sources[1].image)

        let saved = model.saveCurrentToDesktop()

        XCTAssertEqual(saved.count, 2)
        XCTAssertEqual(Set(saved.map(\.lastPathComponent)),
                       Set(sources.map { $0.image.url.lastPathComponent }))
        for source in sources {
            let copy = try XCTUnwrap(saved.first { $0.pathExtension == "jpg" &&
                $0.deletingPathExtension().lastPathComponent == source.image.id })
            XCTAssertEqual(try Data(contentsOf: copy), try Data(contentsOf: source.file))
        }
        XCTAssertNil(model.errorMessage)
    }

    func testMissingSourceFileReportsAnErrorAndLeavesTheDesktopUntouched() async throws {
        let fixture = try SaveFixture()
        defer { fixture.cleanUp() }
        let desktop = SaveDesktop(displayIDs: [11])
        let model = fixture.model(desktop: desktop)
        await model.changeNow()
        let source = try XCTUnwrap(model.currentWallpaperSources.first)

        try FileManager.default.removeItem(at: source.file)
        let saved = model.saveCurrentToDesktop()

        XCTAssertTrue(saved.isEmpty)
        XCTAssertNotNil(model.errorMessage)
        XCTAssertTrue(try fixture.desktopContents().isEmpty)
    }
}

@MainActor
private struct SaveFixture {
    let directory: URL
    let catalog: [Wallpaper]
    let downloader: SaveDownloader

    var desktop: URL { directory.appendingPathComponent("Desktop", isDirectory: true) }
    var wallpapers: URL { directory.appendingPathComponent("Wallpapers", isDirectory: true) }

    init() throws {
        let base = FileManager.default.temporaryDirectory
            .appendingPathComponent("DayGhibliSave-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        directory = base
        let json = #"[{"id":"totoro001","filmID":"totoro","filmTitle":"龙猫","url":"https://www.ghibli.jp/gallery/totoro001.jpg"},{"id":"chihiro001","filmID":"chihiro","filmTitle":"千与千寻","url":"https://www.ghibli.jp/gallery/chihiro001.jpg"},{"id":"aya001","filmID":"aya","filmTitle":"安雅与魔女","url":"https://www.ghibli.jp/gallery/aya001.jpg"}]"#
        catalog = try JSONDecoder().decode([Wallpaper].self, from: Data(json.utf8))
        downloader = SaveDownloader(directory: base.appendingPathComponent("Wallpapers", isDirectory: true))
    }

    func model(desktop: SaveDesktop) -> WallpaperModel {
        WallpaperModel(catalog: catalog, directory: directory, downloader: downloader,
                       desktop: desktop, loginItems: SaveLoginItems(), saveDirectory: self.desktop)
    }

    func desktopContents() throws -> [String] {
        guard FileManager.default.fileExists(atPath: desktop.path) else { return [] }
        return try FileManager.default.contentsOfDirectory(atPath: desktop.path).sorted()
    }

    func cleanUp() { try? FileManager.default.removeItem(at: directory) }
}

private actor SaveDownloader: WallpaperDownloading {
    private let directory: URL

    init(directory: URL) { self.directory = directory }

    func download(_ image: Wallpaper) async throws -> URL {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let file = directory.appendingPathComponent("\(image.id)-\(UUID().uuidString).jpg")
        try Data("file-\(image.id)".utf8).write(to: file)
        return file
    }
}

@MainActor
private final class SaveDesktop: DesktopApplying {
    let displayIDs: [UInt32]
    private var files: [UInt32: URL] = [:]

    init(displayIDs: [UInt32]) { self.displayIDs = displayIDs }

    func displayName(for displayID: UInt32) -> String { "显示器 \(displayID)" }

    func capture() -> [DesktopSnapshot] {
        displayIDs.compactMap { id in
            files[id].map { DesktopSnapshot(displayID: id, url: $0, scaling: nil, clipping: nil, fill: nil) }
        }
    }

    func apply(file: URL) throws {
        for id in displayIDs { files[id] = file }
    }

    func apply(assignments: [DisplayWallpaper]) throws {
        for assignment in assignments { files[assignment.displayID] = assignment.file }
    }

    func restore(_ snapshots: [DesktopSnapshot]) throws {
        for snapshot in snapshots { files[snapshot.displayID] = snapshot.url }
    }
}

@MainActor
private struct SaveLoginItems: LoginItemManaging {
    var isEnabled: Bool { false }
    var needsApproval: Bool { false }
    func setEnabled(_ enabled: Bool) throws {}
    func openSettings() {}
}
