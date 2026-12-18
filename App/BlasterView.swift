import SwiftUI

/// Arma propia dibujada por código: un lanzador de luz visto desde atrás.
struct BlasterView: View {
    let ammo: Double
    let reloading: Bool

    struct Part { let points: [(Double, Double)]; let color: Color }

    // Coordenadas de 0 a 100; el cañón apunta hacia arriba.
    static let parts: [Part] = [
        Part(points: [(43, 4), (57, 4), (60, 30), (40, 30)], color: Color(red: 0.20, green: 0.22, blue: 0.27)),
        Part(points: [(46, 1), (54, 1), (55, 8), (45, 8)], color: Color(red: 1.0, green: 0.42, blue: 0.16)),
        Part(points: [(37, 26), (63, 26), (74, 64), (26, 64)], color: Color(red: 0.91, green: 0.92, blue: 0.94)),
        Part(points: [(37, 26), (43, 26), (37, 64), (26, 64)], color: Color(red: 0.72, green: 0.75, blue: 0.80)),
        Part(points: [(57, 26), (63, 26), (74, 64), (63, 64)], color: Color(red: 0.72, green: 0.75, blue: 0.80)),
        Part(points: [(26, 64), (74, 64), (70, 84), (30, 84)], color: Color(red: 0.13, green: 0.15, blue: 0.19)),
        Part(points: [(40, 84), (60, 84), (64, 100), (36, 100)], color: Color(red: 0.20, green: 0.22, blue: 0.27))
    ]

    var body: some View {
        Canvas { ctx, size in
            func pt(_ p: (Double, Double)) -> CGPoint {
                CGPoint(x: p.0 / 100 * size.width, y: p.1 / 100 * size.height)
            }
            for part in Self.parts {
                var path = Path()
                path.addLines(part.points.map(pt))
                path.closeSubpath()
                ctx.fill(path, with: .color(part.color))
            }
            // Barra de energía: baja con las balas.
            let full = CGRect(x: size.width * 0.47, y: size.height * 0.31, width: size.width * 0.06, height: size.height * 0.28)
            ctx.fill(Path(roundedRect: full, cornerRadius: 4), with: .color(.black.opacity(0.75)))
            let h = full.height * ammo
            let bar = CGRect(x: full.minX, y: full.maxY - h, width: full.width, height: h)
            let color: Color = ammo <= 0.2 ? Color(red: 1, green: 0.3, blue: 0.25) : Color(red: 0.25, green: 0.9, blue: 0.95)
            ctx.fill(Path(roundedRect: bar, cornerRadius: 4), with: .color(color))
        }
        .rotationEffect(.degrees(reloading ? -24 : 0))
        .offset(y: reloading ? 70 : 0)
        .animation(.easeInOut(duration: 0.3), value: reloading)
    }
}
