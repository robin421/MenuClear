import Foundation
import Testing
@testable import MenuClearCore

@Suite("AppConfigStore")
struct AppConfigStoreTests {

    private func makeTempDir() throws -> URL {
        let base = FileManager.default.temporaryDirectory
            .appendingPathComponent("MenuClearTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base
    }

    @Test func testRoundTripSaveAndLoadConfigV1() throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        let store = AppConfigStore(directoryURL: dir)
        var config = AppConfig.default
        config.customAliases["com.tencent.xinWeChat"] = "wx"
        config.expandMode = .floating
        config.spacingPreset = .compact
        config.autoCollapseSeconds = 10
        config.livePixelIconsEnabled = false

        try store.save(config)
        let loaded = store.load()

        if case let .loaded(restored) = loaded {
            #expect(restored == config)
            #expect(restored.schemaVersion == 1)
        } else {
            Issue.record("Expected .loaded, got \(loaded)")
        }
    }

    // Review Focus #5: Corrupt JSON backs up original file without deleting user data
    @Test func testCorruptConfigFallsBackWithoutDeletingFile() throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        let configURL = dir.appendingPathComponent("config.json")
        let corruptPayload = "{ truncated_json: [1, 2"
        try corruptPayload.write(to: configURL, atomically: true, encoding: .utf8)

        let store = AppConfigStore(directoryURL: dir)
        let result = store.load()

        if case let .recoveredDefault(config, backupURL) = result {
            #expect(config == AppConfig.default)
            #expect(FileManager.default.fileExists(atPath: backupURL.path))
            let preserved = try String(contentsOf: backupURL, encoding: .utf8)
            #expect(preserved == corruptPayload)
        } else {
            Issue.record("Expected .recoveredDefault with backupURL, got \(result)")
        }
    }

    // Review Focus #5: Future schemaVersion (> 1) triggers safe backup and defaults
    @Test func testFutureSchemaVersionTriggersSafeBackupAndDefaults() throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        let configURL = dir.appendingPathComponent("config.json")
        let futureJSON = #"{"schemaVersion": 99, "expandMode": "floating"}"#
        try futureJSON.write(to: configURL, atomically: true, encoding: .utf8)

        let store = AppConfigStore(directoryURL: dir)
        let result = store.load()

        if case let .recoveredDefault(config, backupURL) = result {
            #expect(config.schemaVersion == 1)
            #expect(FileManager.default.fileExists(atPath: backupURL.path))
        } else {
            Issue.record("Expected .recoveredDefault for future schemaVersion 99, got \(result)")
        }
    }
}
