import SwiftUI
import UIKit
import DueloCore

struct Popup: Identifiable {
    let id = UUID()
    let zone: Zone
    let x: CGFloat
}

@MainActor
final class GameModel: ObservableObject {
    @Published private(set) var magazine = Magazine(capacity: 30)
    @Published private(set) var target = Health(maximum: 500)
    @Published private(set) var me = Health(maximum: 500)
    @Published private(set) var detection: Detection?
    @Published private(set) var status: String? = "Iniciando cámara"
    @Published private(set) var popups: [Popup] = []
    @Published private(set) var reloading = false
    @Published private(set) var recoil = false
    @Published private(set) var hitFlash = false
    @Published private(set) var hurt = false
    @Published private(set) var shots = 0
    @Published private(set) var hits = 0
    @Published private(set) var lastHit: String?
    @Published var aiming = false
    @Published var showSkeleton = true

    let tracker = PersonTracker()
    private let sound = SoundBank()
    private let light = UIImpactFeedbackGenerator(style: .light)
    private let heavy = UIImpactFeedbackGenerator(style: .heavy)
    private var triggerHeld = false
    private var fireLoop: Task<Void, Never>?
    private var hurtTask: Task<Void, Never>?

    private let fireInterval: Duration = .milliseconds(140)
    private let maxDetectionAge: TimeInterval = 0.25

    func start() {
        tracker.onDetection = { [weak self] in self?.detection = $0 }
        tracker.onStatus = { [weak self] in self?.status = $0 }
        tracker.start()
        sound.start()
        UIApplication.shared.isIdleTimerDisabled = true
    }

    func stop() {
        releaseTrigger()
        tracker.pause()
        UIApplication.shared.isIdleTimerDisabled = false
    }

    // MARK: Gatillo

    func pullTrigger() {
        guard !triggerHeld else { return }
        triggerHeld = true
        guard fireLoop == nil else { return }   // evita disparar más rápido a toques
        fireLoop = Task { [weak self] in
            while let self, self.triggerHeld, !Task.isCancelled {
                self.shoot()
                try? await Task.sleep(for: self.fireInterval)
            }
            self?.fireLoop = nil
        }
    }

    func releaseTrigger() { triggerHeld = false }

    private func shoot() {
        guard !reloading else { return }
        guard magazine.fire() else {
            reload()
            return
        }
        shots += 1
        sound.play(.shot)
        light.impactOccurred()
        recoil = true
        after(.milliseconds(70)) { $0.recoil = false }

        guard !target.isDown else { return }
        let sight = tracker.sight()
        var fresh = detection
        if let d = fresh, let now = tracker.session.currentFrame?.timestamp, now - d.time > maxDetectionAge {
            fresh = nil
        }
        let size = fresh?.imageSize ?? .zero
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        guard let zone = HitEngine.resolve(at: center, detection: fresh, personInSight: sight.person) else { return }
        land(zone, meters: sight.meters)
    }

    private func land(_ zone: Zone, meters: Float?) {
        hits += 1
        target.take(zone.damage)
        sound.play(zone == .head ? .headshot : .hit)
        lastHit = meters.map { "\(zone.title) · \(String(format: "%.1f", $0)) m" } ?? zone.title
        let popup = Popup(zone: zone, x: .random(in: -46...46))
        popups.append(popup)
        hitFlash = true
        after(.milliseconds(110)) { $0.hitFlash = false }
        after(.milliseconds(650)) { m in m.popups.removeAll { $0.id == popup.id } }
        if target.isDown { heavy.impactOccurred() }
    }

    func reload() {
        guard !reloading, magazine.rounds < magazine.capacity else { return }
        reloading = true
        sound.play(.reload)
        after(.milliseconds(1400)) {
            $0.magazine.reload()
            $0.reloading = false
        }
    }

    // MARK: Prueba

    func resetRound() {
        target.reset()
        me.reset()
        magazine.reload()
        shots = 0
        hits = 0
        lastHit = nil
        hurt = false
    }

    /// Muestra cómo se verá cuando el rival te dé. En la versión de duelo llegará por red.
    func simulateIncomingHit() {
        me.take(Zone.torso.damage)
        heavy.impactOccurred()
        sound.play(.hurt)
        hurt = true
        hurtTask?.cancel()
        hurtTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(350))
            if !Task.isCancelled { self?.hurt = false }
        }
    }

    private func after(_ delay: Duration, _ action: @escaping @MainActor (GameModel) -> Void) {
        Task { [weak self] in
            try? await Task.sleep(for: delay)
            if let self { action(self) }
        }
    }
}
