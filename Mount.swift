import AppKit
enum FujiCard {
    static func matches(_ root:URL)->Bool {
        guard root.path.hasPrefix("/Volumes/"),let a=try? root.resourceValues(forKeys:[.volumeIsLocalKey,.volumeIsRemovableKey,.volumeIsEjectableKey]),a.volumeIsLocal==true,(a.volumeIsRemovable==true || a.volumeIsEjectable==true) else {return false}
        let dir=root.appendingPathComponent("DCIM")
        guard let folders=try? FileManager.default.contentsOfDirectory(at:dir,includingPropertiesForKeys:nil,options:.skipsHiddenFiles) else {return false}
        for f in folders where (try? f.resourceValues(forKeys:[.isSymbolicLinkKey]).isSymbolicLink)==false {
            guard let files=FileManager.default.enumerator(at:f,includingPropertiesForKeys:[.isRegularFileKey,.isSymbolicLinkKey],options:[.skipsHiddenFiles,.skipsSubdirectoryDescendants]) else {continue}
            var tested=0
            for case let file as URL in files where ["HIF","HEIF","HEIC"].contains(file.pathExtension.uppercased()) {
                guard let info=try? file.resourceValues(forKeys:[.isRegularFileKey,.isSymbolicLinkKey]),info.isRegularFile==true,info.isSymbolicLink != true else {continue}
                if f.lastPathComponent.uppercased().hasSuffix("_FUJI") {return true}
                if tested>=4 {continue}
                tested+=1
                if let h=try? FileHandle(forReadingFrom:file) {
                    defer {try? h.close()}
                    if let d=try? h.read(upToCount:20480), d.range(of:Data("FUJIFILM".utf8)) != nil {return true}
                }
            }
        }
        return false
    }
}
@main struct Mount {
    static func main() {
        if CommandLine.arguments.count==2 {
            print(FujiCard.matches(URL(fileURLWithPath:CommandLine.arguments[1])))
            return
        }
        let ws=NSWorkspace.shared
        let app=URL(fileURLWithPath:CommandLine.arguments[0]).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let token=ws.notificationCenter.addObserver(forName:NSWorkspace.didMountNotification,object:nil,queue:.main){ n in
            guard let url=n.userInfo?[NSWorkspace.volumeURLUserInfoKey] as? URL else {return}
            DispatchQueue.global(qos:.utility).async {
                guard FujiCard.matches(url) else {return}
                DispatchQueue.main.async {
                    ws.openApplication(at:app,configuration:NSWorkspace.OpenConfiguration()){_,_ in }
                }
            }
        }
        withExtendedLifetime(token){RunLoop.main.run()}
    }
}
