import XCTest
import CoreGraphics
@testable import LichtwahlCore

final class CoreTests: XCTestCase {
    func testOffset() {
        XCTAssertEqual(CameraDate.parse("2020:01:02 01:00:00","+01:00"),
                       Date(timeIntervalSince1970:1577923200))
        XCTAssertNil(CameraDate.parse("bad", nil))
    }

    func testCropInBothOrientations() throws {
        for (w,h) in [(640,480),(480,640),(320,240)] {
            let context = try XCTUnwrap(CGContext(data:nil,width:w,height:h,bitsPerComponent:8,
                bytesPerRow:0,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue))
            let crop = Preview.gridImage(try XCTUnwrap(context.makeImage()))
            XCTAssertEqual(crop.width,w == 320 ? w : 416)
            XCTAssertEqual(crop.height,w == 320 ? h : 416)
        }
    }

    func testArchiveBoundaryAndInvalidContainer() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        defer {try? FileManager.default.removeItem(at:root)}
        let shots = try (0..<4).map { i -> Shot in
            let url = root.appendingPathComponent("fixture-\(i).HIF")
            try Data([0,0,0,8,109,101,116,97]).write(to:url)
            var shot = try XCTUnwrap(Shot(url,metadata:false))
            shot.captured = Date(timeIntervalSince1970:1577966400 - Double(i)*86400)
            return shot
        }
        XCTAssertThrowsError(try Preview.jpeg(shots[0],large:false))
        let result = Sections(shots,[shots[1],shots[3]])
        XCTAssertEqual(result.recent.count,1)
        XCTAssertEqual(result.archive.flatMap(\.items),Array(shots.dropFirst()))
        XCTAssertTrue(Sections(shots,[]).archive.isEmpty)
        XCTAssertTrue(Sections(shots,[shots[0]]).recent.isEmpty)
    }
}
