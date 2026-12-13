import Testing
@testable import MenuClearCore

@Test func coreVersionIsNonEmpty() {
    #expect(!MenuClearCoreVersion.current.isEmpty)
}
