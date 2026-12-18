import XCTest
import CoreGraphics
@testable import DueloCore

final class HitEngineTests: XCTestCase {
    // Persona de pie, de frente, hombros de 100 px.
    let standing = Body(joints: [
        .nose: CGPoint(x: 500, y: 240), .leftEye: CGPoint(x: 510, y: 230), .rightEye: CGPoint(x: 490, y: 230),
        .neck: CGPoint(x: 500, y: 300),
        .leftShoulder: CGPoint(x: 550, y: 300), .rightShoulder: CGPoint(x: 450, y: 300),
        .leftElbow: CGPoint(x: 610, y: 370), .leftWrist: CGPoint(x: 660, y: 440),
        .rightElbow: CGPoint(x: 390, y: 370), .rightWrist: CGPoint(x: 340, y: 440),
        .leftHip: CGPoint(x: 535, y: 450), .rightHip: CGPoint(x: 465, y: 450),
        .leftKnee: CGPoint(x: 540, y: 570), .rightKnee: CGPoint(x: 460, y: 570),
        .leftAnkle: CGPoint(x: 540, y: 690), .rightAnkle: CGPoint(x: 460, y: 690)
    ])

    func shoot(_ x: CGFloat, _ y: CGFloat, person: Bool? = true, faces: [CGRect] = [], bodies: [Body]? = nil) -> Zone? {
        let d = Detection(bodies: bodies ?? [standing], faces: faces, imageSize: CGSize(width: 1440, height: 1920), time: 0)
        return HitEngine.resolve(at: CGPoint(x: x, y: y), detection: d, personInSight: person)
    }

    func testZones() {
        XCTAssertEqual(shoot(500, 235), .head)
        XCTAssertEqual(shoot(500, 380), .torso)
        XCTAssertEqual(shoot(645, 420), .arm)
        XCTAssertEqual(shoot(540, 630), .leg)
    }

    func testBehindFurnitureIsMiss() {
        XCTAssertNil(shoot(500, 380, person: false))
    }

    func testEmptySpaceIsMiss() {
        XCTAssertNil(shoot(900, 380, person: false))
        XCTAssertNil(shoot(900, 380, person: nil))
    }

    func testSmallVisiblePartStillHits() {
        XCTAssertEqual(shoot(900, 900, person: true, bodies: []), .partial)
    }

    func testOnlyFaceVisible() {
        let face = CGRect(x: 700, y: 900, width: 60, height: 70)
        XCTAssertEqual(shoot(730, 935, faces: [face], bodies: []), .head)
    }

    func testNoDetectionYet() {
        XCTAssertNil(HitEngine.resolve(at: .zero, detection: nil, personInSight: nil))
        XCTAssertEqual(HitEngine.resolve(at: .zero, detection: nil, personInSight: true), .partial)
    }

    func testMagazineAndHealth() {
        var m = Magazine(capacity: 2)
        XCTAssertTrue(m.fire()); XCTAssertTrue(m.fire()); XCTAssertFalse(m.fire())
        m.reload()
        XCTAssertEqual(m.rounds, 2)
        var h = Health(maximum: 50)
        h.take(60)
        XCTAssertTrue(h.isDown)
    }
}
