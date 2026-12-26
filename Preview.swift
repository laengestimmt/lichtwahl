import AppKit
import ImageIO

struct Shot: Identifiable, Hashable {
    let url: URL
    let size: Int
    let changed: Date
    var captured: Date
    var cacheID:String { "\(url.path)|\(size)|\(changed.timeIntervalSince1970)" }
    static func ==(a:Shot,b:Shot)->Bool {a.url==b.url && a.changed==b.changed && a.size==b.size}
    func hash(into h:inout Hasher){h.combine(url);h.combine(size);h.combine(changed)}
    var id: URL { url }
    var name: String { url.lastPathComponent }
    init?(_ u: URL, metadata:Bool=true) {
        guard let a = try? u.resourceValues(forKeys: [.isRegularFileKey,.isSymbolicLinkKey,.fileSizeKey,.contentModificationDateKey]),
              a.isRegularFile == true, a.isSymbolicLink != true, let s = a.fileSize, s > 0, let d = a.contentModificationDate else { return nil }
        url = u
        size = s
        changed = d
        captured = metadata ? (CameraDate.original(u) ?? d) : d
    }
    static func scan(_ folder: URL, metadata:Bool=true) throws -> [Shot] {
        var failure: Error?
        guard let e = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: [.isRegularFileKey,.isSymbolicLinkKey,.fileSizeKey,.contentModificationDateKey], options: [.skipsHiddenFiles,.skipsPackageDescendants], errorHandler: { _,err in failure=err; return false }) else { throw CocoaError(.fileReadNoPermission) }
        var result = [Shot]()
        for case let file as URL in e {
            if Task.isCancelled { throw CancellationError() }
            if ["hif","heif","heic"].contains(file.pathExtension.lowercased()), let shot = Shot(file, metadata:metadata) { result.append(shot) }
        }
        if let failure { throw failure }
        return result.sorted { $0.captured == $1.captured ? $0.url.path > $1.url.path : $0.captured > $1.captured }
    }
}

// Read only the metadata and the referenced JPEG byte range for Fujifilm HIF.
private struct Box {
    let data: Data
    func int(_ p: Int, _ n: Int) -> Int {
        guard p >= 0, n <= 4, p+n <= data.count else { return -1 }
        return data[p..<p+n].reduce(0) { ($0 << 8) | Int($1) }
    }
    func type(_ p: Int) -> String {
        guard p >= 0, p+4 <= data.count else { return "" }
        return String(decoding: data[p..<p+4], as: UTF8.self)
    }
    func children(_ offset: Int = 0) -> [(String,Box)] {
        var p = offset, list = [(String,Box)]()
        while p+8 <= data.count && list.count < 1024 {
            let n = int(p,4)
            guard n >= 8, p+n <= data.count else { break }
            list.append((type(p+4),Box(data:data.subdata(in:p+8..<p+n))))
            p += n
        }
        return list
    }
    func child(_ key: String, _ offset: Int = 0) -> Box? {
        children(offset).first { $0.0 == key }?.1
    }
}

enum Preview {
    static func jpeg(_ shot: Shot, large: Bool) throws -> (Data,Int) {
        let handle = try FileHandle(forReadingFrom: shot.url)
        defer { try? handle.close() }
        func read(_ pos: Int,_ n: Int) throws -> Data {
            guard pos >= 0, n > 0, n <= 16_777_216, pos+n <= shot.size else { throw CocoaError(.fileReadCorruptFile) }
            try handle.seek(toOffset:UInt64(pos))
            guard let d = try handle.read(upToCount:n), d.count == n else { throw CocoaError(.fileReadCorruptFile) }
            return d
        }
        var p = 0
        for _ in 0..<24 {
            let head = Box(data: try read(p,8))
            let n = head.int(0,4)
            guard n > 7 else { break }
            if head.type(4) != "meta" { p += n; continue }
            guard n <= 1_048_576 else { break }
            let meta = Box(data:try read(p+8,n-8))
            guard let loc = meta.child("iloc",4), loc.int(0,1)==1, loc.int(4,2)==0x4400,
                  let info = meta.child("iinf",4), info.int(0,1)==0,
                  let refs = meta.child("iref",4), refs.int(0,1)==0,
                  let primary = meta.child("pitm",4)?.int(4,2), primary > 0,
                  let props = meta.child("iprp",4)?.child("ipco") else { break }
            let id = large ? 512 : 513
            guard refs.children(4).contains(where: { k,b in k=="thmb" && b.int(0,2)==id && b.int(2,2)==1 && b.int(4,2)==primary }),
                  info.children(6).contains(where: { k,b in k=="infe" && b.int(4,2)==id && b.type(8)=="jpeg" }),
                  loc.int(6,2) > 0, loc.int(6,2) <= 1024 else { break }
            let turns = props.child("irot")?.int(0,1) ?? 0
            guard (0...3).contains(turns) else { break }
            for i in 0..<loc.int(6,2) {
                let j = 8+i*16
                guard loc.int(j+2,4)==0, loc.int(j+6,2)==1 else { continue }
                if loc.int(j,2)==id {
                    let bytes = try read(loc.int(j+8,4),loc.int(j+12,4))
                    guard bytes.starts(with:[0xff,0xd8]) else { break }
                    return (bytes,turns)
                }
            }
            break
        }
        throw CocoaError(.fileReadCorruptFile)
    }

    // Fujifilm pads the 3:2 photograph inside the 640 × 480 JPEG.
    // Apply the crop only to the grid. The large preview and original stay intact.
    static func gridImage(_ image: CGImage) -> CGImage {
        let w = image.width, h = image.height
        guard min(w,h)==480,max(w,h)==640 else { return image }
        let side = 416
        let box = CGRect(x:(w-side)/2,y:(h-side)/2,width:side,height:side)
        return image.cropping(to:box) ?? image
    }

    static func render(_ shot: Shot, large: Bool = false, strict: Bool = false) -> CGImage? {
        let maxPixel = large ? 1920 : 640
        let options: [CFString:Any] = [kCGImageSourceThumbnailMaxPixelSize:maxPixel,kCGImageSourceShouldCacheImmediately:true,kCGImageSourceCreateThumbnailFromImageAlways:true]
        if let (bytes,turns) = try? jpeg(shot,large:large),
           let src = CGImageSourceCreateWithData(bytes as CFData,nil),
           let image = CGImageSourceCreateThumbnailAtIndex(src,0,options as CFDictionary) {
            if turns == 0 { return image }
            let w = turns%2 == 0 ? image.width : image.height
            let h = turns%2 == 0 ? image.height : image.width
            guard let ctx = CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
            ctx.translateBy(x:CGFloat(w)/2,y:CGFloat(h)/2)
            ctx.rotate(by:CGFloat(turns) * .pi / 2)
            ctx.draw(image,in:CGRect(x:-image.width/2,y:-image.height/2,width:image.width,height:image.height))
            return ctx.makeImage()
        }
        if strict { return nil }
        guard let src = CGImageSourceCreateWithURL(shot.url as CFURL,nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(src,0,[kCGImageSourceThumbnailMaxPixelSize:maxPixel,kCGImageSourceShouldCacheImmediately:true,kCGImageSourceCreateThumbnailFromImageIfAbsent:true,kCGImageSourceCreateThumbnailWithTransform:true] as CFDictionary)
    }
}

final class Thumbnails: @unchecked Sendable {
    static let shared = Thumbnails()
    private let cache = NSCache<NSString,CGImage>()
    private let queue = OperationQueue()
    init() { queue.maxConcurrentOperationCount=3; queue.qualityOfService = .userInitiated; cache.totalCostLimit=160*1024*1024 }
    func load(_ shot: Shot, large: Bool) async -> CGImage? {
        let key = "\(shot.url.path)|\(shot.size)|\(shot.changed.timeIntervalSince1970)|\(large)"
        if let cached = cache.object(forKey:key as NSString) { return cached }
        return await fetch(shot, large, key)
    }
    private func fetch(_ shot: Shot,_ large: Bool,_ key: String) async -> CGImage? {
        let cancelled = Progress(totalUnitCount:1)
        return await withTaskCancellationHandler(operation: {
            await withCheckedContinuation { continuation in
                queue.addOperation {
                    if cancelled.isCancelled { continuation.resume(returning:nil); return }
                    let image = autoreleasepool {
                        Preview.render(shot,large:large).map { large ? $0 : Preview.gridImage($0) }
                    }
                    if let image { self.cache.setObject(image,forKey:key as NSString,cost:image.bytesPerRow*image.height) }
                    continuation.resume(returning:image)
                }
            }
        }, onCancel: { cancelled.cancel() })
    }
}
