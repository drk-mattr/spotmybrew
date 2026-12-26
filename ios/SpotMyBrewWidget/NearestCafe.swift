import Foundation

/// La cafetería que pinta el widget: solo lo necesario de GET /v1/cafes/map (público, no lleva sesión).
/// Este archivo también se compila en la app para poder probarlo.
struct NearestCafe: Codable, Hashable {
    let name: String
    let slug: String?
    let ratingAvg: Double?
    let checkinsCount: Int
    let distanceM: Int

    /// Primero a 2 km; si no hay nada, lo más lejos que acepta el API.
    static let radii = [2_000, 20_000]

    /// Solo cafeterías: este widget se ve manejando, así que las cervecerías no salen.
    static func request(base: URL, lat: Double, lng: Double, radius: Int) -> URLRequest? {
        guard var parts = URLComponents(url: base.appendingPathComponent("v1/cafes/map"), resolvingAgainstBaseURL: false) else { return nil }
        parts.queryItems = [
            URLQueryItem(name: "kind", value: "coffee"),
            URLQueryItem(name: "lat", value: String(lat)),
            URLQueryItem(name: "lng", value: String(lng)),
            URLQueryItem(name: "radius_m", value: String(radius)),
        ]
        return parts.url.map { URLRequest(url: $0, timeoutInterval: 10) }
    }

    /// El más cercano de la respuesta del API, o nil si no hay ninguno.
    static func nearest(in data: Data) throws -> NearestCafe? {
        struct Response: Decodable { let items: [NearestCafe] }
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(Response.self, from: data).items.min { $0.distanceM < $1.distanceM }
    }

    /// Ya tiene calificaciones que mostrar.
    var rating: Double? { checkinsCount > 0 ? ratingAvg : nil }

    /// "350 m", "2.4 km".
    var distanceLabel: String {
        distanceM < 1000 ? "\(distanceM) m" : String(format: "%.1f km", Double(distanceM) / 1000)
    }

    /// Al tocarlo en el iPhone abre el lugar en la app.
    var url: URL? {
        slug.map { URL(string: "https://spotmybrew.com/cafeterias")!.appendingPathComponent($0) }
    }
}
