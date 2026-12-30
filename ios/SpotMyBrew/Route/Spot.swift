import CoreLocation

/// Un lugar en el mapa de navegación: solo lo que hace falta para verlo y llegar a él. Nada social (CarPlay lo prohíbe).
struct Spot: Decodable, Identifiable, Hashable {
    enum Kind: String {
        case coffee, beer

        var symbol: String { self == .coffee ? "cup.and.saucer.fill" : "mug.fill" }
    }

    let id: Int
    let name: String
    let address: String?
    let lat: Double
    let lng: Double
    let kind: Kind
    let ratingAvg: Double?
    let checkinsCount: Int

    private enum CodingKeys: String, CodingKey { case id, name, address, lat, lng, kind, ratingAvg, checkinsCount }

    init(id: Int, name: String, address: String? = nil, lat: Double, lng: Double, kind: Kind, ratingAvg: Double? = nil, checkinsCount: Int = 0) {
        self.id = id; self.name = name; self.address = address; self.lat = lat; self.lng = lng
        self.kind = kind; self.ratingAvg = ratingAvg; self.checkinsCount = checkinsCount
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        address = try c.decodeIfPresent(String.self, forKey: .address)
        lat = try c.decode(Double.self, forKey: .lat)
        lng = try c.decode(Double.self, forKey: .lng)
        // Un tipo desconocido se lee como café, igual que en `PlaceKind`.
        kind = Kind(rawValue: try c.decodeIfPresent(String.self, forKey: .kind) ?? "") ?? .coffee
        ratingAvg = try c.decodeIfPresent(Double.self, forKey: .ratingAvg)
        checkinsCount = try c.decodeIfPresent(Int.self, forKey: .checkinsCount) ?? 0
    }

    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: lat, longitude: lng) }

    func distance(from here: CLLocationCoordinate2D) -> Double { Geo.distance(here, coordinate) }

    /// "★ 4.6" o "Sin calificar".
    var ratingLabel: String {
        guard checkinsCount > 0, let ratingAvg else { return routeText("Sin calificar") }
        return "★ " + String(format: "%.1f", ratingAvg)
    }
}

/// Qué lugares se ven y cuándo volver a pedirlos conforme avanza el coche.
enum SpotArea {
    static let radius = 5_000
    static let maxPins = 80
    /// Lo más que cabe en las listas de CarPlay que usamos.
    static let maxList = 12

    /// Se piden otra vez a la quinta parte del radio: los de adelante ya están cuando llegas.
    static func shouldReload(last: CLLocationCoordinate2D?, here: CLLocationCoordinate2D) -> Bool {
        guard let last else { return true }
        return Geo.distance(last, here) > Double(radius) / 5
    }

    static func nearest(_ spots: [Spot], to here: CLLocationCoordinate2D, limit: Int) -> [Spot] {
        Array(spots.sorted { $0.distance(from: here) < $1.distance(from: here) }.prefix(limit))
    }
}

/// GET /v1/cafes/map: público, sin sesión.
struct SpotAPI {
    var base = (Bundle.main.object(forInfoDictionaryKey: "API_BASE_URL") as? String).flatMap(URL.init(string:))
    var session = URLSession.shared

    func url(lat: Double, lng: Double, radius: Int) -> URL? {
        guard let base, var parts = URLComponents(url: base.appendingPathComponent("v1/cafes/map"), resolvingAgainstBaseURL: false) else { return nil }
        parts.queryItems = [
            URLQueryItem(name: "lat", value: String(lat)),
            URLQueryItem(name: "lng", value: String(lng)),
            URLQueryItem(name: "radius_m", value: String(radius)),
        ]
        return parts.url
    }

    static func decode(_ data: Data) throws -> [Spot] {
        struct Response: Decodable { let items: [Spot] }
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(Response.self, from: data).items
    }

    func spots(near here: CLLocationCoordinate2D, radius: Int = SpotArea.radius) async throws -> [Spot] {
        guard let url = url(lat: here.latitude, lng: here.longitude, radius: radius) else { throw URLError(.badURL) }
        let (data, response) = try await session.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try Self.decode(data)
    }
}

extension Spot {
    init(_ cafe: Cafe) {
        self.init(id: cafe.id, name: cafe.name, address: cafe.address, lat: cafe.lat, lng: cafe.lng,
                  kind: cafe.kind == .beer ? .beer : .coffee, ratingAvg: cafe.ratingAvg, checkinsCount: cafe.checkinsCount)
    }
}
