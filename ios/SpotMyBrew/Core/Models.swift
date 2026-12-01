import Foundation

struct User: Codable, Identifiable, Hashable {
    let id: Int
    let username: String?
    let displayName: String?
    let avatarUrl: URL?
    let checkinsCount: Int
    let cafesCount: Int
    let followingCount: Int
    let followersCount: Int
    let following: Bool?

    var handle: String { username.map { "@\($0)" } ?? "Alguien" }
}

struct Me: Codable {
    let id: Int
    let email: String
    let username: String?
    let displayName: String?
    let needsUsername: Bool
    let followingCount: Int
}

struct Cafe: Codable, Identifiable, Hashable {
    let id: Int
    let placeId: String?
    let name: String
    let address: String?
    let lat: Double
    let lng: Double
    let ratingAvg: Double?
    let checkinsCount: Int
    let distanceM: Int?
}

/// Resultado de /v1/places. `id` es nil si la cafetería todavía no está en nuestra base.
struct Place: Codable, Hashable, Identifiable {
    let id: Int?
    let placeId: String?
    let name: String
    let address: String?
    let lat: Double
    let lng: Double
    let ratingAvg: Double?
    let checkinsCount: Int
    let distanceM: Int?

    var key: String { placeId ?? "cafe-\(id ?? 0)" }
}

struct CheckinUser: Codable, Hashable {
    let id: Int
    let username: String?
    let displayName: String?
    let avatarUrl: URL?
}

struct CheckinCafe: Codable, Hashable {
    let id: Int
    let name: String
    let ratingAvg: Double?
}

struct Checkin: Codable, Identifiable, Hashable {
    let id: Int
    let rating: Double
    let drink: String?
    let note: String?
    let photoUrl: URL?
    let createdAt: Date
    let user: CheckinUser
    let cafe: CheckinCafe
}

struct Page<T: Codable>: Codable {
    let items: [T]
    let nextBefore: Int?
}

struct Items<T: Codable>: Codable {
    let items: [T]
}

/// Lo que necesita la pantalla de estrellas: una cafetería nuestra o un lugar de Google.
struct RateTarget: Hashable {
    let name: String
    let address: String?
    let cafeId: Int?
    let placeId: String?

    init(place: Place) {
        name = place.name; address = place.address; cafeId = place.id; placeId = place.placeId
    }

    init(cafe: Cafe) {
        name = cafe.name; address = cafe.address; cafeId = cafe.id; placeId = cafe.placeId
    }
}

struct CheckinResult: Codable, Hashable {
    let checkin: Checkin
    let cafesCount: Int
}
