import Foundation

public enum DeepLink: Equatable, Sendable {
    case profile(profileId: UUID)
    case route(profileId: UUID, routeId: UUID)

    public var url: URL {
        switch self {
        case .profile(let profileId):
            return URL(string: "\(PendlConstants.urlScheme)://profile/\(profileId.uuidString)")!
        case .route(let profileId, let routeId):
            return URL(string: "\(PendlConstants.urlScheme)://route/\(profileId.uuidString)/\(routeId.uuidString)")!
        }
    }

    public static func profileURL(profileId: UUID) -> URL {
        DeepLink.profile(profileId: profileId).url
    }

    public static func routeURL(profileId: UUID, routeId: UUID) -> URL {
        DeepLink.route(profileId: profileId, routeId: routeId).url
    }

    public static func parse(_ url: URL) -> DeepLink? {
        guard url.scheme?.lowercased() == PendlConstants.urlScheme else {
            return nil
        }

        let parts = url.pathComponents.filter { $0 != "/" }
        switch url.host?.lowercased() {
        case "profile":
            guard parts.count >= 1, let profileId = UUID(uuidString: parts[0]) else {
                return nil
            }
            return .profile(profileId: profileId)
        case "route":
            guard parts.count >= 2,
                  let profileId = UUID(uuidString: parts[0]),
                  let routeId = UUID(uuidString: parts[1]) else {
                return nil
            }
            return .route(profileId: profileId, routeId: routeId)
        default:
            return nil
        }
    }
}
