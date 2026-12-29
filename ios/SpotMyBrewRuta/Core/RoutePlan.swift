import CoreLocation

/// Hacia dónde se da la vuelta. MapKit no lo dice (solo da el texto), así que sale de la forma de la ruta.
enum Turn: Equatable {
    case straight, slightLeft, slightRight, left, right, uTurn, arrive

    /// `angle`: grados que cambia el rumbo; positivo a la derecha.
    init(angle: Double) {
        switch abs(angle) {
        case ..<20: self = .straight
        case ..<50: self = angle > 0 ? .slightRight : .slightLeft
        case ..<160: self = angle > 0 ? .right : .left
        default: self = .uTurn
        }
    }

    var symbol: String {
        switch self {
        case .straight: "arrow.up"
        case .slightLeft: "arrow.up.left"
        case .slightRight: "arrow.up.right"
        case .left: "arrow.turn.up.left"
        case .right: "arrow.turn.up.right"
        case .uTurn: "arrow.uturn.down"
        case .arrive: "flag.checkered"
        }
    }
}

/// Una ruta calculada, y en qué parte de ella va el coche.
struct RoutePlan {
    struct Maneuver: Equatable {
        let instruction: String
        /// Metros desde el inicio de la ruta hasta donde se hace.
        let at: Double
        let turn: Turn

        /// "Gira a la derecha por Avenida Jalisco" da "Avenida Jalisco". nil si no menciona una calle.
        var road: String? {
            for word in [" por ", " onto "] {
                if let range = instruction.range(of: word) { return String(instruction[range.upperBound...]) }
            }
            return nil
        }
    }

    struct Progress: Equatable {
        /// Metros recorridos sobre la ruta.
        var along: Double
        /// Metros entre el coche y la ruta.
        var offset: Double
        /// Posición en `maneuvers`.
        var next: Int
        var toNext: Double
        var remaining: Double
        var timeRemaining: TimeInterval
    }

    let coordinates: [CLLocationCoordinate2D]
    /// Metros desde el inicio hasta cada coordenada.
    let marks: [Double]
    /// Nunca vacía: la última siempre es la llegada.
    let maneuvers: [Maneuver]
    let travelTime: TimeInterval

    var length: Double { marks.last ?? 0 }

    /// Cada paso trae la indicación que se hace al terminar su tramo (así los entrega MKRoute). nil si no hay camino.
    init?(steps: [(instruction: String, coordinates: [CLLocationCoordinate2D])], travelTime: TimeInterval, arrival: String) {
        var coordinates: [CLLocationCoordinate2D] = []
        var marks: [Double] = []
        var turns: [(String, Double)] = []
        for step in steps {
            for c in step.coordinates {
                if let last = coordinates.last {
                    let d = Geo.distance(last, c)
                    if d > 0.5 { coordinates.append(c); marks.append(marks.last! + d) }
                } else {
                    coordinates.append(c); marks.append(0)
                }
            }
            if !step.instruction.isEmpty, let end = marks.last { turns.append((step.instruction, end)) }
        }
        guard coordinates.count > 1, let length = marks.last else { return nil }
        self.coordinates = coordinates
        self.marks = marks
        self.travelTime = travelTime
        // Lo que se indica en el punto de salida ya está hecho, y lo del final lo dice la llegada.
        maneuvers = turns.filter { $0.1 > 1 && $0.1 < length - 1 }.map { text, at in
            Maneuver(instruction: text, at: at, turn: Self.turn(at: at, coordinates, marks))
        } + [Maneuver(instruction: arrival, at: length, turn: .arrive)]
    }

    /// Punto a `distance` metros del inicio.
    private static func point(at distance: Double, _ coordinates: [CLLocationCoordinate2D], _ marks: [Double]) -> CLLocationCoordinate2D {
        guard let i = marks.firstIndex(where: { $0 >= distance }), i > 0 else {
            return distance <= 0 ? coordinates[0] : coordinates[coordinates.count - 1]
        }
        let a = coordinates[i - 1], b = coordinates[i]
        let t = (distance - marks[i - 1]) / (marks[i] - marks[i - 1])
        return CLLocationCoordinate2D(latitude: a.latitude + (b.latitude - a.latitude) * t, longitude: a.longitude + (b.longitude - a.longitude) * t)
    }

    /// Compara el rumbo 25 m antes y 25 m después.
    private static func turn(at distance: Double, _ coordinates: [CLLocationCoordinate2D], _ marks: [Double]) -> Turn {
        let here = point(at: distance, coordinates, marks)
        let before = Geo.bearing(point(at: distance - 25, coordinates, marks), here)
        let after = Geo.bearing(here, point(at: distance + 25, coordinates, marks))
        var angle = after - before
        if angle > 180 { angle -= 360 }
        if angle < -180 { angle += 360 }
        return Turn(angle: angle)
    }

    /// Solo busca cerca de donde ibas: si la ruta pasa dos veces por la misma calle no se brinca al otro paso.
    func progress(at here: CLLocationCoordinate2D, after last: Double = 0) -> Progress {
        var best: (along: Double, offset: Double)?
        for i in 1..<coordinates.count {
            guard marks[i] >= last - 50 else { continue }
            if marks[i - 1] > last + 2_000 { break }
            let p = Geo.project(here, on: coordinates[i - 1], coordinates[i])
            if p.offset < best?.offset ?? .infinity {
                best = (marks[i - 1] + (marks[i] - marks[i - 1]) * p.fraction, p.offset)
            }
        }
        let along = best?.along ?? last
        let next = maneuvers.firstIndex { $0.at > along + 5 } ?? maneuvers.count - 1
        let remaining = max(0, length - along)
        return Progress(
            along: along, offset: best?.offset ?? .infinity, next: next,
            toNext: max(0, maneuvers[next].at - along), remaining: remaining,
            timeRemaining: length > 0 ? travelTime * remaining / length : 0
        )
    }

    static let arrivalDistance = 30.0
}

/// Decide si el coche se salió de la ruta: varias lecturas seguidas lejos, para no recalcular por un brinco del GPS.
struct OffRouteDetector {
    private var strikes = 0

    mutating func update(offset: Double, accuracy: Double) -> Bool {
        strikes = offset > max(40, accuracy * 1.5) ? strikes + 1 : 0
        return strikes >= 3
    }

    mutating func reset() { strikes = 0 }
}

/// Decide qué decir y cuándo: un aviso con tiempo y otro al llegar a la vuelta, cada uno una sola vez.
struct Announcer {
    enum Prompt: Equatable {
        case ahead(meters: Int, maneuver: Int)
        case now(maneuver: Int)
    }

    private var aheadSaid = -1
    private var nowSaid = -1

    mutating func prompt(next: Int, toNext: Double, speed: Double) -> Prompt? {
        // Lejos: unos 25 s antes, entre 200 m y 1 km. Cerca: unos 5 s antes, mínimo 35 m.
        let now = max(35, speed * 5)
        let ahead = min(1_000, max(200, speed * 25))
        if toNext <= now {
            guard nowSaid != next else { return nil }
            nowSaid = next
            aheadSaid = next
            return .now(maneuver: next)
        }
        if toNext <= ahead, aheadSaid != next {
            aheadSaid = next
            let step = toNext < 300 ? 50.0 : 100.0
            return .ahead(meters: Int((toNext / step).rounded() * step), maneuver: next)
        }
        return nil
    }
}
