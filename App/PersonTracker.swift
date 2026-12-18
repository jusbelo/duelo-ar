import ARKit
import Vision
import DueloCore

/// Busca personas en la cámara: esqueleto y rostro con Vision, silueta con ARKit.
final class PersonTracker: NSObject, ARSessionDelegate {
    let session = ARSession()
    var onDetection: (@MainActor (Detection) -> Void)?
    var onStatus: (@MainActor (String?) -> Void)?

    private let queue = DispatchQueue(label: "duelo.vision", qos: .userInitiated)
    private var busy = false   // solo se toca en el hilo principal
    private static let minConfidence: Float = 0.35

    func start() {
        guard ARWorldTrackingConfiguration.isSupported else {
            report("Este celular no es compatible con realidad aumentada")
            return
        }
        let config = ARWorldTrackingConfiguration()
        if ARWorldTrackingConfiguration.supportsFrameSemantics(.personSegmentationWithDepth) {
            config.frameSemantics = .personSegmentationWithDepth
        }
        session.delegate = self
        session.run(config)
    }

    func pause() { session.pause() }

    // MARK: Lectura en el centro de la mira

    /// ¿Hay una persona justo en la mira, y a cuántos metros?
    func sight() -> (person: Bool?, meters: Float?) {
        guard let frame = session.currentFrame, let mask = frame.segmentationBuffer else { return (nil, nil) }
        CVPixelBufferLockBaseAddress(mask, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(mask, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(mask) else { return (nil, nil) }
        let w = CVPixelBufferGetWidth(mask), h = CVPixelBufferGetHeight(mask)
        let stride = CVPixelBufferGetBytesPerRow(mask)
        let bytes = base.assumingMemoryBound(to: UInt8.self)

        // Ventana de 3x3: basta con 3 puntos de persona para contar.
        var count = 0
        for dy in -1...1 {
            for dx in -1...1 where bytes[(h / 2 + dy) * stride + w / 2 + dx] == ARFrame.SegmentationClass.person.rawValue {
                count += 1
            }
        }
        let person = count >= 3
        return (person, person ? frame.estimatedDepthData.flatMap(Self.centerDepth) : nil)
    }

    private static func centerDepth(_ buffer: CVPixelBuffer) -> Float? {
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        guard CVPixelBufferGetPixelFormatType(buffer) == kCVPixelFormatType_DepthFloat32,
              let base = CVPixelBufferGetBaseAddress(buffer) else { return nil }
        let w = CVPixelBufferGetWidth(buffer), h = CVPixelBufferGetHeight(buffer)
        let row = base.advanced(by: (h / 2) * CVPixelBufferGetBytesPerRow(buffer)).assumingMemoryBound(to: Float32.self)
        let d = row[w / 2]
        return d.isFinite && d > 0 ? d : nil
    }

    // MARK: ARSessionDelegate

    func session(_ session: ARSession, didUpdate frame: ARFrame) {
        guard !busy else { return }
        busy = true
        let image = frame.capturedImage
        let time = frame.timestamp
        queue.async {
            let detection = Self.detect(image, time: time)
            DispatchQueue.main.async {
                self.busy = false
                self.onDetection?(detection)
            }
        }
    }

    func session(_ session: ARSession, cameraDidChangeTrackingState camera: ARCamera) {
        switch camera.trackingState {
        case .normal: report(nil)
        case .notAvailable: report("Iniciando cámara")
        case .limited(let reason):
            switch reason {
            case .insufficientFeatures: report("Hay poca luz o una pared lisa: mueve la cámara")
            case .excessiveMotion: report("Muy rápido: estabiliza un momento")
            default: report("Reconociendo el lugar")
            }
        }
    }

    func session(_ session: ARSession, didFailWithError error: Error) {
        if let e = error as? ARError, e.code == .cameraUnauthorized {
            report("Activa la cámara en Ajustes > Duelo AR")
        } else {
            report("La cámara falló: cierra y abre la app")
        }
    }

    private func report(_ text: String?) {
        DispatchQueue.main.async { self.onStatus?(text) }
    }

    // MARK: Vision

    private static func detect(_ image: CVPixelBuffer, time: TimeInterval) -> Detection {
        // La cámara entrega la imagen echada; con .right la leemos en vertical.
        let size = CGSize(width: CVPixelBufferGetHeight(image), height: CVPixelBufferGetWidth(image))
        let pose = VNDetectHumanBodyPoseRequest()
        let face = VNDetectFaceRectanglesRequest()
        try? VNImageRequestHandler(cvPixelBuffer: image, orientation: .right).perform([pose, face])

        let bodies: [Body] = (pose.results ?? []).compactMap { person in
            guard let points = try? person.recognizedPoints(.all) else { return nil }
            var joints: [DueloCore.Joint: CGPoint] = [:]
            for (joint, name) in names {
                guard let p = points[name], p.confidence >= minConfidence else { continue }
                joints[joint] = CGPoint(x: p.location.x * size.width, y: (1 - p.location.y) * size.height)
            }
            return joints.count >= 3 ? Body(joints: joints) : nil
        }
        let faces: [CGRect] = (face.results ?? []).map { f in
            let b = f.boundingBox
            return CGRect(x: b.minX * size.width, y: (1 - b.maxY) * size.height,
                          width: b.width * size.width, height: b.height * size.height)
        }
        return Detection(bodies: bodies, faces: faces, imageSize: size, time: time)
    }

    private static let names: [DueloCore.Joint: VNHumanBodyPoseObservation.JointName] = [
        .nose: .nose, .leftEye: .leftEye, .rightEye: .rightEye, .leftEar: .leftEar, .rightEar: .rightEar,
        .neck: .neck, .leftShoulder: .leftShoulder, .rightShoulder: .rightShoulder,
        .leftElbow: .leftElbow, .rightElbow: .rightElbow, .leftWrist: .leftWrist, .rightWrist: .rightWrist,
        .leftHip: .leftHip, .rightHip: .rightHip, .leftKnee: .leftKnee, .rightKnee: .rightKnee,
        .leftAnkle: .leftAnkle, .rightAnkle: .rightAnkle
    ]
}
