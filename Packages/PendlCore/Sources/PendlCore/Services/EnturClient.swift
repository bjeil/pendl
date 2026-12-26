import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public enum EnturError: LocalizedError, Sendable {
    case invalidURL
    case httpError(statusCode: Int)
    case graphQLError(message: String)
    case decodingError(message: String)
    case emptyResponse

    public var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Ugyldig adresse mot Entur."
        case .httpError(let statusCode):
            return "Entur svarte med feilkode \(statusCode)."
        case .graphQLError(let message):
            return "Entur-spørringen feilet: \(message)"
        case .decodingError(let message):
            return "Kunne ikke tolke svar fra Entur: \(message)"
        case .emptyResponse:
            return "Entur returnerte tomt svar."
        }
    }
}

public protocol EnturClientProtocol: Sendable {
    func fetchDepartures(
        for route: RouteWatch,
        count: Int,
        clientName: String
    ) async throws -> [Departure]

    func searchStops(
        query: String,
        focus: GeoCoordinate?,
        clientName: String
    ) async throws -> [StopSearchResult]

    func fetchStopPlaceMetadata(
        stopPlaceId: String,
        clientName: String
    ) async throws -> StopPlaceMetadata
}

public struct EnturClient: EnturClientProtocol, Sendable {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func fetchDepartures(
        for route: RouteWatch,
        count: Int,
        clientName: String
    ) async throws -> [Departure] {
        let clampedCount = max(1, min(count, 50))
        let hasLineId = (route.lineId?.isEmpty == false)

        if hasLineId, let lineId = route.lineId {
            let calls = try await performDeparturesRequest(
                stopPlaceId: route.stopPlaceId,
                quayId: route.quayId,
                lineIds: [lineId],
                count: clampedCount,
                clientName: clientName
            )
            if !calls.isEmpty {
                return calls
            }

            // Fallback if Entur line ID changed across timetable updates: query unfiltered and match publicCode.
            if let publicCode = route.linePublicCode, !publicCode.isEmpty {
                let broadCount = min(max(clampedCount * 5, 30), 100)
                let allCalls = try await performDeparturesRequest(
                    stopPlaceId: route.stopPlaceId,
                    quayId: route.quayId,
                    lineIds: nil,
                    count: broadCount,
                    clientName: clientName
                )
                return allCalls
                    .filter { dep in
                        dep.linePublicCode.caseInsensitiveCompare(publicCode) == .orderedSame &&
                        (route.transportMode == .unknown || dep.transportMode == route.transportMode)
                    }
                    .prefix(clampedCount)
                    .map { $0 }
            }
            return []
        }

        let allCalls = try await performDeparturesRequest(
            stopPlaceId: route.stopPlaceId,
            quayId: route.quayId,
            lineIds: nil,
            count: clampedCount,
            clientName: clientName
        )

        if let publicCode = route.linePublicCode, !publicCode.isEmpty {
            return allCalls
                .filter { $0.linePublicCode.caseInsensitiveCompare(publicCode) == .orderedSame }
                .prefix(clampedCount)
                .map { $0 }
        }

        return allCalls
    }

    public func searchStops(
        query: String,
        focus: GeoCoordinate? = nil,
        clientName: String
    ) async throws -> [StopSearchResult] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        guard var components = URLComponents(url: PendlConstants.enturGeocoderEndpoint, resolvingAgainstBaseURL: false) else {
            throw EnturError.invalidURL
        }

        var items: [URLQueryItem] = [
            URLQueryItem(name: "text", value: trimmed),
            URLQueryItem(name: "lang", value: "no"),
            URLQueryItem(name: "layers", value: "venue"),
            URLQueryItem(name: "size", value: "10")
        ]
        if let focus {
            items.append(URLQueryItem(name: "focus.point.lat", value: String(focus.latitude)))
            items.append(URLQueryItem(name: "focus.point.lon", value: String(focus.longitude)))
        }
        components.queryItems = items

        guard let url = components.url else {
            throw EnturError.invalidURL
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 12
        request.setValue(clientName, forHTTPHeaderField: "ET-Client-Name")

        let (data, response) = try await session.data(for: request)
        try Self.validateHTTPResponse(response)
        return try EnturDecoder.decodeGeocoderSearch(data: data)
    }

    public func fetchStopPlaceMetadata(
        stopPlaceId: String,
        clientName: String
    ) async throws -> StopPlaceMetadata {
        let query = """
        query StopPlaceMetadata($stopPlaceId: String!) {
          stopPlace(id: $stopPlaceId) {
            id
            name
            latitude
            longitude
            quays {
              id
              name
              publicCode
              description
              lines {
                id
                publicCode
                name
                transportMode
                presentation {
                  colour
                  textColour
                }
              }
            }
          }
        }
        """

        let body = GraphQLRequest(query: query, variables: ["stopPlaceId": .string(stopPlaceId)])
        let data = try await sendGraphQL(body: body, clientName: clientName)
        return try EnturDecoder.decodeStopPlaceMetadata(data: data)
    }

    // MARK: - Private

    private func performDeparturesRequest(
        stopPlaceId: String,
        quayId: String?,
        lineIds: [String]?,
        count: Int,
        clientName: String
    ) async throws -> [Departure] {
        let useQuay = (quayId?.isEmpty == false)
        let hasWhitelist = (lineIds?.isEmpty == false)

        let query: String
        var variables: [String: JSONValue] = ["count": .int(count)]

        if useQuay, let quayId {
            variables["quayId"] = .string(quayId)
            if hasWhitelist, let lineIds {
                variables["lineIds"] = .stringArray(lineIds)
                query = Self.quayFilteredQuery
            } else {
                query = Self.quayUnfilteredQuery
            }
        } else {
            variables["stopPlaceId"] = .string(stopPlaceId)
            if hasWhitelist, let lineIds {
                variables["lineIds"] = .stringArray(lineIds)
                query = Self.stopPlaceFilteredQuery
            } else {
                query = Self.stopPlaceUnfilteredQuery
            }
        }

        let body = GraphQLRequest(query: query, variables: variables)
        let data = try await sendGraphQL(body: body, clientName: clientName)
        return try EnturDecoder.decodeDepartures(data: data)
    }

    private func sendGraphQL(body: GraphQLRequest, clientName: String) async throws -> Data {
        var request = URLRequest(url: PendlConstants.enturGraphQLEndpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 12
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(clientName, forHTTPHeaderField: "ET-Client-Name")
        request.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await session.data(for: request)
        try Self.validateHTTPResponse(response)
        return data
    }

    private static func validateHTTPResponse(_ response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse else {
            throw EnturError.emptyResponse
        }
        guard (200...299).contains(http.statusCode) else {
            throw EnturError.httpError(statusCode: http.statusCode)
        }
    }

    // Verified against Entur Journey Planner v3 (arrivalDeparture: departures, no omitNonBoarding).
    private static let estimatedCallFields = """
      realtime
      aimedDepartureTime
      expectedDepartureTime
      cancellation
      destinationDisplay {
        frontText
      }
      quay {
        id
        publicCode
      }
      serviceJourney {
        line {
          id
          publicCode
          name
          transportMode
          presentation {
            colour
            textColour
          }
        }
      }
    """

    private static let quayFilteredQuery = """
    query QuayDeparturesFiltered($quayId: String!, $lineIds: [ID!], $count: Int!) {
      quay(id: $quayId) {
        id
        estimatedCalls(timeRange: 86400, numberOfDepartures: $count, arrivalDeparture: departures, whiteListed: { lines: $lineIds }) {
    \(estimatedCallFields)
        }
      }
    }
    """

    private static let quayUnfilteredQuery = """
    query QuayDepartures($quayId: String!, $count: Int!) {
      quay(id: $quayId) {
        id
        estimatedCalls(timeRange: 86400, numberOfDepartures: $count, arrivalDeparture: departures) {
    \(estimatedCallFields)
        }
      }
    }
    """

    private static let stopPlaceFilteredQuery = """
    query StopPlaceDeparturesFiltered($stopPlaceId: String!, $lineIds: [ID!], $count: Int!) {
      stopPlace(id: $stopPlaceId) {
        id
        estimatedCalls(timeRange: 86400, numberOfDepartures: $count, arrivalDeparture: departures, whiteListed: { lines: $lineIds }) {
    \(estimatedCallFields)
        }
      }
    }
    """

    private static let stopPlaceUnfilteredQuery = """
    query StopPlaceDepartures($stopPlaceId: String!, $count: Int!) {
      stopPlace(id: $stopPlaceId) {
        id
        estimatedCalls(timeRange: 86400, numberOfDepartures: $count, arrivalDeparture: departures) {
    \(estimatedCallFields)
        }
      }
    }
    """
}

// MARK: - GraphQL Request Helpers

private struct GraphQLRequest: Encodable {
    let query: String
    let variables: [String: JSONValue]
}

private enum JSONValue: Encodable {
    case string(String)
    case int(Int)
    case stringArray([String])

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let value):
            try container.encode(value)
        case .int(let value):
            try container.encode(value)
        case .stringArray(let values):
            try container.encode(values)
        }
    }
}

// MARK: - Decoder

public enum EnturDecoder {
    public static func decodeDepartures(data: Data) throws -> [Departure] {
        let envelope: GraphQLEnvelope<DeparturesPayload>
        do {
            envelope = try JSONDecoder().decode(GraphQLEnvelope<DeparturesPayload>.self, from: data)
        } catch {
            throw EnturError.decodingError(message: error.localizedDescription)
        }

        if let firstError = envelope.errors?.first {
            throw EnturError.graphQLError(message: firstError.message)
        }

        guard let payload = envelope.data else {
            throw EnturError.emptyResponse
        }

        let rawCalls = payload.quay?.estimatedCalls ?? payload.stopPlace?.estimatedCalls ?? []
        var departures: [Departure] = []
        departures.reserveCapacity(rawCalls.count)

        for call in rawCalls {
            guard let aimed = parseISO8601(call.aimedDepartureTime) else {
                continue
            }
            let expected = call.expectedDepartureTime.flatMap(parseISO8601) ?? aimed
            let line = call.serviceJourney.line
            let mode = TransportMode(enturValue: line.transportMode)
            let destination = call.destinationDisplay?.frontText ?? ""

            departures.append(
                Departure(
                    lineId: line.id,
                    linePublicCode: line.publicCode ?? line.name ?? "",
                    transportMode: mode,
                    destination: destination,
                    quayId: call.quay?.id,
                    quayPublicCode: call.quay?.publicCode,
                    aimedDepartureTime: aimed,
                    expectedDepartureTime: expected,
                    isRealtime: call.realtime ?? false,
                    isCancelled: call.cancellation ?? false,
                    colourHex: normalizedHex(line.presentation?.colour),
                    textColourHex: normalizedHex(line.presentation?.textColour)
                )
            )
        }

        return departures.sorted { $0.expectedDepartureTime < $1.expectedDepartureTime }
    }

    public static func decodeStopPlaceMetadata(data: Data) throws -> StopPlaceMetadata {
        let envelope: GraphQLEnvelope<StopPlaceMetadataPayload>
        do {
            envelope = try JSONDecoder().decode(GraphQLEnvelope<StopPlaceMetadataPayload>.self, from: data)
        } catch {
            throw EnturError.decodingError(message: error.localizedDescription)
        }

        if let firstError = envelope.errors?.first {
            throw EnturError.graphQLError(message: firstError.message)
        }

        guard let sp = envelope.data?.stopPlace else {
            throw EnturError.emptyResponse
        }

        let coord: GeoCoordinate?
        if let lat = sp.latitude, let lon = sp.longitude {
            coord = GeoCoordinate(latitude: lat, longitude: lon)
        } else {
            coord = nil
        }

        let quays = (sp.quays ?? [])
            .map { q in
                let lines = (q.lines ?? [])
                    .map { l in
                        LineMetadata(
                            id: l.id,
                            publicCode: l.publicCode ?? l.name ?? "",
                            name: l.name ?? l.publicCode ?? "",
                            transportMode: TransportMode(enturValue: l.transportMode),
                            colourHex: normalizedHex(l.presentation?.colour),
                            textColourHex: normalizedHex(l.presentation?.textColour)
                        )
                    }
                    .sorted { $0.publicCode.localizedStandardCompare($1.publicCode) == .orderedAscending }

                return QuayMetadata(
                    id: q.id,
                    name: q.name,
                    publicCode: q.publicCode,
                    description: q.description,
                    lines: lines
                )
            }
            .sorted { lhs, rhs in
                (lhs.publicCode ?? "ZZZ").localizedStandardCompare(rhs.publicCode ?? "ZZZ") == .orderedAscending
            }

        return StopPlaceMetadata(
            id: sp.id,
            name: sp.name,
            coordinate: coord,
            quays: quays
        )
    }

    public static func decodeGeocoderSearch(data: Data) throws -> [StopSearchResult] {
        let decoded: GeocoderResponse
        do {
            decoded = try JSONDecoder().decode(GeocoderResponse.self, from: data)
        } catch {
            throw EnturError.decodingError(message: error.localizedDescription)
        }

        return decoded.features.compactMap { feature in
            let props = feature.properties
            guard let id = props.id, let name = props.name else { return nil }
            let coord: GeoCoordinate?
            if let coords = feature.geometry?.coordinates, coords.count >= 2 {
                // GeoJSON order is [longitude, latitude]
                coord = GeoCoordinate(latitude: coords[1], longitude: coords[0])
            } else {
                coord = nil
            }
            return StopSearchResult(
                id: id,
                name: name,
                locality: props.locality,
                county: props.county,
                coordinate: coord,
                categories: props.category ?? []
            )
        }
    }

    public static func parseISO8601(_ value: String) -> Date? {
        isoLock.lock()
        defer { isoLock.unlock() }
        if let date = isoWithFractional.date(from: value) {
            return date
        }
        return isoStandard.date(from: value)
    }

    private static let isoLock = NSLock()
    private static let isoWithFractional: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
    private static let isoStandard: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    private static func normalizedHex(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "#")))
        return trimmed.isEmpty ? nil : trimmed.uppercased()
    }
}

// MARK: - Wire DTOs

private struct GraphQLEnvelope<T: Decodable>: Decodable {
    let data: T?
    let errors: [GraphQLErrorDTO]?
}

private struct GraphQLErrorDTO: Decodable {
    let message: String
}

private struct DeparturesPayload: Decodable {
    let quay: EstimatedCallsHolder?
    let stopPlace: EstimatedCallsHolder?
}

private struct EstimatedCallsHolder: Decodable {
    let estimatedCalls: [EstimatedCallDTO]
}

private struct EstimatedCallDTO: Decodable {
    let realtime: Bool?
    let aimedDepartureTime: String
    let expectedDepartureTime: String?
    let cancellation: Bool?
    let destinationDisplay: DestinationDisplayDTO?
    let quay: QuayRefDTO?
    let serviceJourney: ServiceJourneyDTO
}

private struct DestinationDisplayDTO: Decodable {
    let frontText: String?
}

private struct QuayRefDTO: Decodable {
    let id: String?
    let publicCode: String?
}

private struct ServiceJourneyDTO: Decodable {
    let line: LineDTO
}

private struct LineDTO: Decodable {
    let id: String
    let publicCode: String?
    let name: String?
    let transportMode: String?
    let presentation: PresentationDTO?
}

private struct PresentationDTO: Decodable {
    let colour: String?
    let textColour: String?
}

private struct StopPlaceMetadataPayload: Decodable {
    let stopPlace: StopPlaceDTO?
}

private struct StopPlaceDTO: Decodable {
    let id: String
    let name: String
    let latitude: Double?
    let longitude: Double?
    let quays: [QuayDTO]?
}

private struct QuayDTO: Decodable {
    let id: String
    let name: String
    let publicCode: String?
    let description: String?
    let lines: [LineDTO]?
}

private struct GeocoderResponse: Decodable {
    let features: [GeocoderFeature]
}

private struct GeocoderFeature: Decodable {
    let properties: GeocoderProperties
    let geometry: GeocoderGeometry?
}

private struct GeocoderProperties: Decodable {
    let id: String?
    let name: String?
    let locality: String?
    let county: String?
    let category: [String]?
}

private struct GeocoderGeometry: Decodable {
    let coordinates: [Double]?
}
