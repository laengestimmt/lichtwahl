import AppKit
@main struct Test {
 static func main() throws {
    let list = try Shot.scan(URL(fileURLWithPath:CommandLine.arguments[1]))
    print("Dateien",list.count)
    for large in [false,true] {
        let start = Date()
        var ok = 0, portrait = 0
        for shot in list {
            autoreleasepool {
                if let img = Preview.render(shot,large:large,strict:true), max(img.width,img.height)==(large ? 1920:640) {
                    ok += 1
                    if img.height > img.width { portrait += 1 }
                }
            }
        }
        print("Groß",large,"OK",ok,"Hochformat",portrait,"Sekunden",Date().timeIntervalSince(start))
        guard ok == list.count, ok > 0 else {exit(1)}
    }
 }
}
