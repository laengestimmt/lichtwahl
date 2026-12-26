import AppKit
@main struct Preflight {
    static func main() throws {
        let root = URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
        let keys: Set<URLResourceKey> = [.volumeIsInternalKey,.volumeIsLocalKey]
        let a = try root.resourceValues(forKeys:keys)
        print("internal",a.volumeIsInternal as Any,"local",a.volumeIsLocal as Any)
        let files = try Shot.scan(root)
        for f in files { try autoreleasepool {
           let url = try Original.validate(f)
           precondition(url == f.url)
        } }
        print("Originale geprüft",files.count)
    }
}
