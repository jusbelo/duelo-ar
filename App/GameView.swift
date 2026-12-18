import SwiftUI
import DueloCore

private let cyan = Color(red: 0.25, green: 0.9, blue: 0.95)
private let orange = Color(red: 1.0, green: 0.42, blue: 0.16)

struct GameView: View {
    @StateObject private var game = GameModel()
    @Environment(\.scenePhase) private var phase

    var body: some View {
        ZStack {
            Color.black
            // Cámara y esqueleto se amplían juntos, así la mira sigue siendo el centro.
            ZStack {
                CameraView(session: game.tracker.session)
                if game.showSkeleton, let d = game.detection { SkeletonView(detection: d) }
            }
            .scaleEffect(game.aiming ? 1.7 : 1)
            .animation(.easeOut(duration: 0.15), value: game.aiming)

            Crosshair(hit: game.hitFlash, aiming: game.aiming)
            popups
            hurtEdges
        }
        .ignoresSafeArea()
        .overlay { hud }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .onChange(of: phase, initial: true) { _, new in
            if new == .active { game.start() } else { game.stop() }
        }
    }

    private var popups: some View {
        ForEach(game.popups) { p in
            DamagePopup(popup: p)
        }
    }

    private var hurtEdges: some View {
        GeometryReader { g in
            let low = game.me.current <= 125
            RadialGradient(colors: [.clear, .red.opacity(0.85)], center: .center,
                           startRadius: g.size.width * 0.42, endRadius: g.size.height * 0.62)
                .opacity(game.hurt ? 1 : (low ? 0.4 : 0))
                .animation(.easeOut(duration: 0.3), value: game.hurt)
        }
        .allowsHitTesting(false)
    }

    private var hud: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 16) {
                HealthBar(title: "TÚ", health: game.me, color: cyan)
                HealthBar(title: "BLANCO", health: game.target, color: orange)
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)

            if let message = game.status {
                Text(message).chip().padding(.top, 12)
            } else if let last = game.lastHit {
                Text(last).chip().padding(.top, 12)
            }
            Spacer()
            if game.target.isDown { downCard }
            Spacer()
            testRow
            controls
        }
    }

    private var downCard: some View {
        VStack(spacing: 12) {
            Text("BLANCO ELIMINADO").font(.title2.bold())
            Text("\(game.hits) aciertos de \(game.shots) disparos")
            Button("Otra ronda") { game.resetRound() }
                .font(.headline)
                .padding(.horizontal, 28)
                .frame(minHeight: 48)
                .background(orange, in: Capsule())
        }
        .foregroundStyle(.white)
        .padding(24)
        .background(.black.opacity(0.75), in: RoundedRectangle(cornerRadius: 20))
    }

    private var testRow: some View {
        HStack(spacing: 10) {
            Button(game.showSkeleton ? "Ocultar cuerpo" : "Ver cuerpo") { game.showSkeleton.toggle() }
            Button("Simular golpe") { game.simulateIncomingHit() }
            Button("Reiniciar") { game.resetRound() }
        }
        .buttonStyle(TestButton())
        .padding(.bottom, 4)
    }

    private var controls: some View {
        ZStack(alignment: .bottom) {
            BlasterView(ammo: Double(game.magazine.rounds) / Double(game.magazine.capacity), reloading: game.reloading)
                .frame(width: 190, height: 230)
                .offset(y: game.recoil ? 16 : 0)
                .animation(.easeOut(duration: 0.06), value: game.recoil)
                .allowsHitTesting(false)

            HStack(alignment: .bottom) {
                Button { game.aiming.toggle() } label: {
                    Text("MIRA").roundControl(size: 76, fill: game.aiming ? cyan.opacity(0.55) : .black.opacity(0.35))
                }
                Spacer()
                VStack(spacing: 14) {
                    Button { game.reload() } label: {
                        VStack(spacing: 0) {
                            Text("\(game.magazine.rounds)").font(.title2.bold().monospacedDigit())
                            Text(game.reloading ? "..." : "RECARGAR").font(.system(size: 10, weight: .bold))
                        }
                        .foregroundStyle(game.magazine.rounds <= 6 ? orange : .white)
                        .frame(width: 76, height: 56)
                    }
                    Text("FUEGO")
                        .roundControl(size: 96, fill: orange.opacity(0.6))
                        .gesture(DragGesture(minimumDistance: 0)
                            .onChanged { _ in game.pullTrigger() }
                            .onEnded { _ in game.releaseTrigger() })
                        .accessibilityAddTraits(.isButton)
                }
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 22)
        }
    }
}

private struct HealthBar: View {
    let title: String
    let health: Health
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.caption.bold())
                Spacer()
                Text("\(health.current)").font(.headline.monospacedDigit())
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(.black.opacity(0.45))
                    Capsule().fill(color)
                        .frame(width: g.size.width * CGFloat(health.current) / CGFloat(health.maximum))
                }
            }
            .frame(height: 8)
            .animation(.easeOut(duration: 0.2), value: health.current)
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.6), radius: 3)
    }
}

private struct Crosshair: View {
    let hit: Bool
    let aiming: Bool

    var body: some View {
        ZStack {
            Circle().fill(hit ? orange : .white).frame(width: 5, height: 5)
            ForEach(0..<4, id: \.self) { i in
                Capsule().fill(hit ? orange : .white)
                    .frame(width: 3, height: 14)
                    .offset(y: aiming ? -14 : -22)
                    .rotationEffect(.degrees(Double(i) * 90 + (hit ? 45 : 0)))
            }
        }
        .shadow(color: .black.opacity(0.7), radius: 2)
        .allowsHitTesting(false)
    }
}

private struct DamagePopup: View {
    let popup: Popup
    @State private var up = false

    var body: some View {
        Text("\(popup.zone.damage)")
            .font(.system(size: popup.zone == .head ? 44 : 32, weight: .heavy).monospacedDigit())
            .foregroundStyle(popup.zone == .head ? orange : .white)
            .shadow(color: .black, radius: 3)
            .offset(x: popup.x, y: up ? -110 : -50)
            .opacity(up ? 0 : 1)
            .onAppear { withAnimation(.easeOut(duration: 0.6)) { up = true } }
            .allowsHitTesting(false)
    }
}

/// Dibuja lo que el juego cree ver. Sirve para revisar la precisión.
private struct SkeletonView: View {
    let detection: Detection

    private static let bones: [(Joint, Joint)] = [
        (.nose, .neck), (.leftShoulder, .rightShoulder),
        (.leftShoulder, .leftElbow), (.leftElbow, .leftWrist), (.rightShoulder, .rightElbow), (.rightElbow, .rightWrist),
        (.leftShoulder, .leftHip), (.rightShoulder, .rightHip), (.leftHip, .rightHip),
        (.leftHip, .leftKnee), (.leftKnee, .leftAnkle), (.rightHip, .rightKnee), (.rightKnee, .rightAnkle)
    ]

    var body: some View {
        Canvas { ctx, size in
            let image = detection.imageSize
            guard image.width > 0, image.height > 0 else { return }
            // La cámara llena la pantalla y recorta lo que sobra, centrada.
            let k = max(size.width / image.width, size.height / image.height)
            func map(_ p: CGPoint) -> CGPoint {
                CGPoint(x: size.width / 2 + (p.x - image.width / 2) * k,
                        y: size.height / 2 + (p.y - image.height / 2) * k)
            }
            for body in detection.bodies {
                var path = Path()
                for (a, b) in Self.bones {
                    guard let p = body.joints[a], let q = body.joints[b] else { continue }
                    path.move(to: map(p))
                    path.addLine(to: map(q))
                }
                ctx.stroke(path, with: .color(cyan.opacity(0.8)), lineWidth: 2.5)
            }
            for f in detection.faces {
                let o = map(f.origin)
                let r = CGRect(x: o.x, y: o.y, width: f.width * k, height: f.height * k)
                ctx.stroke(Path(ellipseIn: r), with: .color(orange.opacity(0.9)), lineWidth: 2.5)
            }
        }
        .allowsHitTesting(false)
    }
}

private struct TestButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .background(.black.opacity(configuration.isPressed ? 0.7 : 0.45), in: Capsule())
    }
}

private extension View {
    func chip() -> some View {
        font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(.black.opacity(0.55), in: Capsule())
    }

    func roundControl(size: CGFloat, fill: Color) -> some View {
        font(.subheadline.bold())
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(fill, in: Circle())
            .overlay(Circle().stroke(.white.opacity(0.8), lineWidth: 2))
            .contentShape(Circle())
    }
}
