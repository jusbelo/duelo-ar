import Foundation
import CoreGraphics

// Reglas del disparo. Sin cámara ni pantalla, para poder probarlas solas.
// Coordenadas: píxeles de la imagen en vertical, con el origen arriba a la izquierda.

public enum Joint: String, CaseIterable, Sendable {
    case nose, leftEye, rightEye, leftEar, rightEar, neck
    case leftShoulder, rightShoulder, leftElbow, rightElbow, leftWrist, rightWrist
    case leftHip, rightHip, leftKnee, rightKnee, leftAnkle, rightAnkle
}

public enum Zone: String, Sendable {
    case head, torso, arm, leg, partial

    public var title: String {
        switch self {
        case .head: return "CABEZA"
        case .torso: return "TORSO"
        case .arm: return "BRAZO"
        case .leg: return "PIERNA"
        case .partial: return "CUERPO"
        }
    }

    /// Daño por bala. Cambia estos números para balancear el juego.
    public var damage: Int {
        switch self {
        case .head: return 60
        case .torso: return 30
        case .leg: return 20
        case .arm: return 15
        case .partial: return 15
        }
    }
}

public struct Body: Sendable {
    public var joints: [Joint: CGPoint]
    public init(joints: [Joint: CGPoint]) { self.joints = joints }
}

public struct Detection: Sendable {
    public var bodies: [Body]
    public var faces: [CGRect]
    public var imageSize: CGSize
    public var time: TimeInterval

    public init(bodies: [Body], faces: [CGRect], imageSize: CGSize, time: TimeInterval) {
        self.bodies = bodies
        self.faces = faces
        self.imageSize = imageSize
        self.time = time
    }
}

public enum HitEngine {
    /// - personInSight: lo que dice la silueta de ARKit en el centro de la mira.
    ///   `nil` si el celular no la ofrece; entonces decide solo el esqueleto.
    public static func resolve(at p: CGPoint, detection: Detection?, personInSight: Bool?) -> Zone? {
        if personInSight == false { return nil }
        let zone = detection.flatMap { classify(p, in: $0) }
        if let zone { return zone }
        // Hay persona en la mira, pero se ve muy poco para saber qué parte es.
        return personInSight == true ? .partial : nil
    }

    static func classify(_ p: CGPoint, in d: Detection) -> Zone? {
        for f in d.faces where f.insetBy(dx: -f.width * 0.15, dy: -f.height * 0.2).contains(p) {
            return .head
        }
        let zones = d.bodies.compactMap { zone(of: p, body: $0) }
        return zones.max { $0.damage < $1.damage }
    }

    static func zone(of p: CGPoint, body: Body) -> Zone? {
        let j = body.joints
        let face = [Joint.nose, .leftEye, .rightEye, .leftEar, .rightEar].compactMap { j[$0] }
        let shoulders = gap(j[.leftShoulder], j[.rightShoulder])

        var headRadius: CGFloat = 0
        if !face.isEmpty {
            let c = CGPoint(x: face.map(\.x).reduce(0, +) / CGFloat(face.count),
                            y: face.map(\.y).reduce(0, +) / CGFloat(face.count))
            headRadius = max(shoulders * 0.33,
                             gap(j[.leftEar], j[.rightEar]) * 0.75,
                             gap(j[.leftEye], j[.rightEye]) * 1.8,
                             gap(j[.neck], c) * 0.6)
            if distance(p, c) <= headRadius { return .head }
        }

        let torsoLength = max(gap(j[.leftShoulder], j[.leftHip]), gap(j[.rightShoulder], j[.rightHip]))
        let unit = max(shoulders, torsoLength * 0.7, headRadius * 3)
        guard unit > 0 else { return nil }

        if let ls = j[.leftShoulder], let rs = j[.rightShoulder] {
            // Si la cadera está tapada se estima; la silueta evita dar a través de un mueble.
            let drop = unit * 1.35
            let lh = j[.leftHip] ?? CGPoint(x: ls.x, y: ls.y + drop)
            let rh = j[.rightHip] ?? CGPoint(x: rs.x, y: rs.y + drop)
            if near(p, polygon: [ls, rs, rh, lh], margin: unit * 0.14) { return .torso }
        }

        let arms: [(Joint, Joint)] = [(.leftShoulder, .leftElbow), (.leftElbow, .leftWrist),
                                      (.rightShoulder, .rightElbow), (.rightElbow, .rightWrist)]
        if touches(p, arms, j, radius: unit * 0.2) { return .arm }

        let legs: [(Joint, Joint)] = [(.leftHip, .leftKnee), (.leftKnee, .leftAnkle),
                                      (.rightHip, .rightKnee), (.rightKnee, .rightAnkle)]
        if touches(p, legs, j, radius: unit * 0.26) { return .leg }
        return nil
    }

    // MARK: Geometría

    static func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
        let dx = a.x - b.x, dy = a.y - b.y
        return (dx * dx + dy * dy).squareRoot()
    }

    static func gap(_ a: CGPoint?, _ b: CGPoint?) -> CGFloat {
        guard let a, let b else { return 0 }
        return distance(a, b)
    }

    static func distance(_ p: CGPoint, toSegment a: CGPoint, _ b: CGPoint) -> CGFloat {
        let dx = b.x - a.x, dy = b.y - a.y
        let len2 = dx * dx + dy * dy
        guard len2 > 0 else { return distance(p, a) }
        let t = min(1, max(0, ((p.x - a.x) * dx + (p.y - a.y) * dy) / len2))
        return distance(p, CGPoint(x: a.x + t * dx, y: a.y + t * dy))
    }

    static func touches(_ p: CGPoint, _ bones: [(Joint, Joint)], _ j: [Joint: CGPoint], radius: CGFloat) -> Bool {
        bones.contains { bone in
            guard let a = j[bone.0], let b = j[bone.1] else { return false }
            return distance(p, toSegment: a, b) <= radius
        }
    }

    static func near(_ p: CGPoint, polygon v: [CGPoint], margin: CGFloat) -> Bool {
        var inside = false
        var k = v.count - 1
        for i in v.indices {
            if distance(p, toSegment: v[i], v[k]) <= margin { return true }
            if (v[i].y > p.y) != (v[k].y > p.y) {
                let x = (v[k].x - v[i].x) * (p.y - v[i].y) / (v[k].y - v[i].y) + v[i].x
                if p.x < x { inside.toggle() }
            }
            k = i
        }
        return inside
    }
}

public struct Magazine: Sendable {
    public let capacity: Int
    public private(set) var rounds: Int

    public init(capacity: Int) {
        self.capacity = capacity
        self.rounds = capacity
    }

    public mutating func fire() -> Bool {
        guard rounds > 0 else { return false }
        rounds -= 1
        return true
    }

    public mutating func reload() { rounds = capacity }
}

public struct Health: Sendable {
    public let maximum: Int
    public private(set) var current: Int

    public init(maximum: Int) {
        self.maximum = maximum
        self.current = maximum
    }

    public var isDown: Bool { current == 0 }
    public mutating func take(_ damage: Int) { current = max(0, current - damage) }
    public mutating func reset() { current = maximum }
}
