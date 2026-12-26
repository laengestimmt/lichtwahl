import Foundation
import ImageIO

enum CameraDate {
    // Read EXIF DateTimeOriginal from the first Fujifilm EXIF block without decoding HEVC.
    static func original(_ url: URL) -> Date? {
        guard let h = try? FileHandle(forReadingFrom:url) else {return nil}
        defer {try? h.close()}
        if let data = try? h.read(upToCount:20480), let range=data.range(of:Data("Exif\0\0".utf8)) {
            let b=Array(data[range.upperBound...])
            let little=b.starts(with:[73,73,42,0])
            func num(_ p:Int,_ n:Int)->Int {
                guard p>=0,p+n<=b.count else {return -1}
                return (0..<n).reduce(0){$0 | Int(b[p+$1]) << (8*(little ? $1 : n-1-$1))}
            }
            func entry(_ dir:Int,_ tag:Int)->Int? {
                let count=num(dir,2)
                guard count>0,count<512 else {return nil}
                for i in 0..<count {
                    let p=dir+2+i*12
                    if num(p,2)==tag {return num(p+8,4)}
                }
                return nil
            }
            if (little || b.starts(with:[77,77,0,42])),let ex=entry(num(4,4),0x8769),let t=entry(ex,0x9003),t>=0,t+19<=b.count {
                let raw=String(decoding:b[t..<t+19],as:UTF8.self)
                if let z=entry(ex,0x9011),z>=0,z+6<=b.count, let date=parse(raw,String(decoding:b[z..<z+6],as:UTF8.self)) {return date}
                if let date=parse(raw,nil){return date}
            }
        }
        guard let src=CGImageSourceCreateWithURL(url as CFURL,nil),
              let p=CGImageSourceCopyPropertiesAtIndex(src,0,nil) as? [CFString:Any],
              let ex=p[kCGImagePropertyExifDictionary] as? [CFString:Any],
              let raw=ex[kCGImagePropertyExifDateTimeOriginal] as? String else {return nil}
        return parse(raw,ex[kCGImagePropertyExifOffsetTimeOriginal] as? String)
    }
    static func parse(_ raw:String,_ zone:String?)->Date? {
        let df=DateFormatter()
        df.locale=Locale(identifier:"en_US_POSIX")
        df.dateFormat="yyyy:MM:dd HH:mm:ss"+(zone == nil ? "" : "XXXXX")
        return df.date(from:raw+(zone ?? ""))
    }
}
extension Shot {
    var key:String { "\(name)|\(size)|\(Int(captured.timeIntervalSince1970))" }
}
struct DayGroup: Identifiable {
    let id:Date
    let items:[Shot]
    var title:String {
        let c=Calendar.current
        if c.isDateInToday(id){return "Heute"}
        if c.isDateInYesterday(id){return "Gestern"}
        let f=DateFormatter()
        f.locale=Locale(identifier:"de_DE")
        f.dateFormat=c.isDate(id,equalTo:Date(),toGranularity:.year) ? "EEEE, d. MMMM" : "d. MMMM yyyy"
        return f.string(from:id)
    }
    static func groups(_ items:[Shot])->[DayGroup] {
        let cal=Calendar.current
        var days=[DayGroup]()
        var index=0
        while index<items.count {
            let day=cal.startOfDay(for:items[index].captured)
            var end=index+1
            while end<items.count && cal.isDate(items[end].captured,inSameDayAs:day){end+=1}
            days.append(DayGroup(id:day,items:Array(items[index..<end])))
            index=end
        }
        return days
    }
}
