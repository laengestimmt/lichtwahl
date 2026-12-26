import SwiftUI
import Photos

enum ImportFailure: LocalizedError {
    case denied, changed(String)
    var errorDescription: String? {
        switch self {
        case .denied: return "Bitte erlaube Lichtwahl in den Systemeinstellungen unter „Datenschutz & Sicherheit“ → „Fotos“ das Hinzufügen von Fotos."
        case .changed(let name): return "Die Datei \(name) wurde geändert oder ist nicht verfügbar. Karte prüfen und neu laden."
        }
    }
}

enum Original {
    static func validate(_ s: Shot) throws -> URL {
        guard Shot(s.url) == s, FileManager.default.isReadableFile(atPath:s.url.path),
              let src = CGImageSourceCreateWithURL(s.url as CFURL,nil),
              CGImageSourceGetCount(src)>0, let type = CGImageSourceGetType(src) as String?,
              ["public.heic","public.heif"].contains(type) else { throw ImportFailure.changed(s.name) }
        return s.url
    }
    static func add(_ batch: [Shot]) async throws {
        for s in batch { _ = try validate(s) }
        try await PHPhotoLibrary.shared().performChanges {
            for s in batch {
                let request = PHAssetCreationRequest.forAsset()
                let options = PHAssetResourceCreationOptions()
                options.shouldMoveFile = false
                options.originalFilename = s.name
                request.addResource(with:.photo,fileURL:s.url,options:options)
            }
        }
    }
}

@MainActor final class Library: ObservableObject {
    @Published var folder: URL?
    @Published var shots = [Shot]()
    @Published var selected = Set<Shot>()
    @Published var imported = Set<Shot>()
    @Published var search = ""
    @Published var busy = false
    @Published var importing = false
    @Published var cancel = false
    @Published var completed = 0
    @Published var total = 0
    @Published var note: String?
    @Published var focus: Shot?
    @Published var cards = [URL]()
    private var anchor: Shot?
    private var scan: Task<[Shot],Error>?
    private var generation = UUID()
    private var started = false
    var filtered: [Shot] { search.isEmpty ? shots : shots.filter { $0.name.localizedCaseInsensitiveContains(search) } }
    var title: String { guard let f = folder else { return "Keine Quelle" }; return f.lastPathComponent.uppercased()=="DCIM" ? f.deletingLastPathComponent().lastPathComponent : f.lastPathComponent }
    func start() {
        if started { return }
        started = true
        discover()
    }
    func discover() {
        let volumes = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys:[.volumeIsInternalKey,.volumeIsRemovableKey,.volumeIsEjectableKey,.volumeIsLocalKey],options:[.skipHiddenVolumes]) ?? []
        cards = volumes.compactMap { u -> URL? in
            guard u.path.hasPrefix("/Volumes/"),let a = try? u.resourceValues(forKeys:[.volumeIsInternalKey,.volumeIsRemovableKey,.volumeIsEjectableKey,.volumeIsLocalKey]), a.volumeIsLocal == true, (a.volumeIsInternal == false || a.volumeIsRemovable == true || a.volumeIsEjectable == true) else {return nil}
            let d = u.appendingPathComponent("DCIM",isDirectory:true)
            return FileManager.default.fileExists(atPath:d.path) ? d : nil
        }
        if importing { return }
        if let f = folder, f.path.hasPrefix("/Volumes/"), !FileManager.default.fileExists(atPath:f.path) {
            generation=UUID(); scan?.cancel(); busy=false; folder=nil; shots=[]; selected=[]; focus=nil
        }
        if folder == nil, cards.count == 1 { load(cards[0]) }
    }
    func choose() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories=true
        panel.canChooseFiles=false
        panel.prompt="Ordner öffnen"
        if panel.runModal() == .OK, let u=panel.url { load(u) }
    }
    func load(_ source: URL) {
        guard !importing else {return}
        let token=UUID()
        generation=token
        scan?.cancel()
        let keep = source == folder ? selected : []
        busy=true; shots=[]; search=""; folder=source; selected=[]; focus=nil; anchor=nil
        let t = Task.detached(priority:.userInitiated) { try Shot.scan(source) }
        scan=t
        Task {
            let result = await t.result
            guard generation == token else { return }
            busy=false
            switch result {
            case .success(let list): shots=list; selected=keep.intersection(list)
            case .failure(let err): note="Ordner konnte nicht gelesen werden. \(err.localizedDescription)"
            }
        }
    }
    func toggle(_ s: Shot) {
        guard !importing, !imported.contains(s) else {return}
        if NSEvent.modifierFlags.contains(.shift), let anchor {
            let all = filtered
            if let a=all.firstIndex(of:anchor), let b=all.firstIndex(of:s) {
                selected.formUnion(all[min(a,b)...max(a,b)].filter { !imported.contains($0) })
                return
            }
        }
        anchor=s
        if !selected.insert(s).inserted { selected.remove(s) }
    }
    func step(_ delta: Int) {
        let all=filtered
        if let focus, let i=all.firstIndex(of:focus), all.indices.contains(i+delta) { self.focus=all[i+delta] }
    }
    func send() {
        guard !importing, !selected.isEmpty else {return}
        let files = shots.filter { selected.contains($0) && !imported.contains($0) }
        importing=true; total=files.count; completed=0; cancel=false
        Task {
            defer { importing=false; discover() }
            do {
                let permission = await PHPhotoLibrary.requestAuthorization(for:.addOnly)
                guard permission == .authorized || permission == .limited else { throw ImportFailure.denied }
                for i in stride(from:0,to:files.count,by:10) {
                    if cancel { break }
                    let batch=Array(files[i..<min(files.count,i+10)])
                    try await Original.add(batch)
                    imported.formUnion(batch); selected.subtract(batch); completed += batch.count
                }
                note="\(completed) von \(total) Originalen zu Fotos hinzugefügt." + (completed<total ? " Der Import wurde gestoppt." : "")
            } catch {
                note="\(completed) von \(total) hinzugefügt. \(error.localizedDescription) Die übrigen Bilder bleiben ausgewählt, solange die Quelle verfügbar ist."
            }
        }
    }
}
