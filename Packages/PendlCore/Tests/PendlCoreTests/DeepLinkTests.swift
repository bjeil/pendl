import XCTest
@testable import PendlCore

final class DeepLinkTests: XCTestCase {
    func testProfileDeepLinkRoundTrip() {
        let profileId = DefaultConfiguration.sandnesProfileId
        let url = DeepLink.profileURL(profileId: profileId)
        XCTAssertEqual(DeepLink.parse(url), .profile(profileId: profileId))
    }

    func testRouteDeepLinkRoundTrip() {
        let profileId = DefaultConfiguration.sandnesProfileId
        let routeId = DefaultConfiguration.sandnesSentrumL5Id
        let url = DeepLink.routeURL(profileId: profileId, routeId: routeId)
        XCTAssertEqual(DeepLink.parse(url), .route(profileId: profileId, routeId: routeId))
    }

    func testInvalidSchemeReturnsNil() {
        let url = URL(string: "https://example.com/route/123/456")!
        XCTAssertNil(DeepLink.parse(url))
    }
}
