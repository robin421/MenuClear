import Testing
@testable import MenuClearCore

@Suite("LicenseManager")
struct LicenseManagerTests {

    @Test func testPublicBetaUnlocksAllProFeatures() {
        let provider = PublicBetaLicenseProvider()
        let gate = FeatureGate(provider: provider)

        #expect(provider.status == .publicBeta)
        for feature in ProFeature.allCases {
            #expect(gate.isUnlocked(feature) == true)
        }
    }

    @Test func testFreeTierLocksProFeaturesAndAllowsCore() {
        let provider = PreviewFreeLicenseProvider()
        let gate = FeatureGate(provider: provider)

        #expect(provider.status == .free)
        for feature in ProFeature.allCases {
            #expect(gate.isUnlocked(feature) == false)
        }
    }
}
