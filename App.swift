import SwiftUI

@main struct Lichtwahl: App {
    @StateObject private var library = Library()
    var body: some Scene {
        Window("Lichtwahl",id:"main") {
            Browser().environmentObject(library)
                .frame(minWidth:810,minHeight:520)
                .onAppear { library.start(); NSApp.activate(ignoringOtherApps:true) }
                .onReceive(NSWorkspace.shared.notificationCenter.publisher(for:NSWorkspace.didMountNotification)) { _ in library.discover() }
                .onReceive(NSWorkspace.shared.notificationCenter.publisher(for:NSWorkspace.didUnmountNotification)) { _ in library.discover() }
        }
        .defaultSize(width:1120,height:740)
        .commands { CommandGroup(replacing:.newItem) {} }
    }
}

struct Picture: View {
    let shot: Shot
    var large=false
    @State private var bitmap: CGImage?
    @State private var failed=false
    var body: some View {
        ZStack {
            Color.black.opacity(0.94)
            if let bitmap {
                Image(decorative:bitmap,scale:1).resizable().scaledToFit()
            } else if failed {
                Label("Keine Vorschau",systemImage:"photo.badge.exclamationmark").foregroundStyle(.white)
            } else { ProgressView().controlSize(.small).colorScheme(.dark) }
        }.task(id:shot) {
            failed=false; bitmap=nil
            let result = await Thumbnails.shared.load(shot,large:large)
            if !Task.isCancelled { bitmap=result; failed=result == nil }
        }
    }
}

struct Tile: View {
    @EnvironmentObject var lib: Library
    let shot: Shot
    @State private var hover=false
    var body: some View {
        let picked=lib.selected.contains(shot)
        let done=lib.imported.contains(shot)
        VStack(spacing:6) {
            ZStack(alignment:.topTrailing) {
                Button { lib.toggle(shot) } label: {
                    Picture(shot:shot).aspectRatio(1.38,contentMode:.fit)
                        .clipShape(RoundedRectangle(cornerRadius:9))
                        .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(picked ? Color.accentColor : .clear,lineWidth:3))
                        .overlay(alignment:.topLeading) {
                            Image(systemName:done ? "checkmark.seal.fill" : picked ? "checkmark.circle.fill" : "circle")
                                .font(.system(size:20,weight:.medium)).symbolRenderingMode(.palette)
                                .foregroundStyle(.white,done ? Color.green : Color.accentColor)
                                .background(.black.opacity(0.4),in:Circle()).padding(9)
                        }
                }.buttonStyle(.plain).accessibilityLabel(shot.name).accessibilityValue(done ? "Importiert" : picked ? "Ausgewählt" : "Nicht ausgewählt")
                if hover {
                    Button {lib.focus=shot} label: { Image(systemName:"arrow.up.left.and.arrow.down.right").padding(7).background(.black.opacity(0.7),in:Circle()).foregroundStyle(.white) }
                        .buttonStyle(.plain).padding(6).help("Große Vorschau")
                }
            }
            HStack {
                Text(shot.name).font(.system(size:12,weight:.medium)).lineLimit(1).truncationMode(.middle)
                Spacer()
                Text(done ? "In Fotos" : ByteCountFormatter.string(fromByteCount:Int64(shot.size),countStyle:.file)).font(.caption).foregroundStyle(.secondary)
            }.padding(.horizontal,3)
        }.onHover {hover=$0}
        .contextMenu { Button("Große Vorschau") {lib.focus=shot} }
    }
}

struct Detail: View {
    @EnvironmentObject var lib: Library
    var body: some View {
        VStack(spacing:0) {
            if let current=lib.focus {
                Picture(shot:current,large:true).id(current)
                HStack(spacing:14) {
                    Button {lib.step(-1)} label:{Image(systemName:"chevron.left")}.keyboardShortcut(.leftArrow,modifiers:[])
                    Button {lib.step(1)} label:{Image(systemName:"chevron.right")}.keyboardShortcut(.rightArrow,modifiers:[])
                    Text(current.name).font(.headline)
                    Spacer()
                    Button(lib.imported.contains(current) ? "Importiert" : lib.selected.contains(current) ? "Abwählen" : "Auswählen") {lib.toggle(current)}.keyboardShortcut(.space,modifiers:[]).disabled(lib.imported.contains(current))
                    Button("Fertig"){lib.focus=nil}.keyboardShortcut(.cancelAction)
                }.padding()
            }
        }.frame(width:min(960,(NSScreen.main?.visibleFrame.width ?? 1040)-100),height:min(740,(NSScreen.main?.visibleFrame.height ?? 850)-145))
    }
}

struct Browser: View {
    @EnvironmentObject var lib: Library
    @State private var zoom=212.0
    @State private var confirm=false
    var body: some View {
        let list=lib.filtered
        VStack(spacing:0) {
            HStack(spacing:14) {
                Image(systemName:"sdcard.fill").font(.title).foregroundStyle(Color.accentColor)
                VStack(alignment:.leading,spacing:2) {
                    Text(lib.title).font(.title3.bold()).lineLimit(1)
                    Text("\(list.count) Aufnahmen").foregroundStyle(.secondary).font(.callout)
                }.help(lib.folder?.path ?? "Karte einstecken")
                Menu {
                    ForEach(lib.cards,id:\.self) { u in Button(u.deletingLastPathComponent().lastPathComponent) {lib.load(u)} }
                    Button("Ordner öffnen …"){lib.choose()}.keyboardShortcut("o")
                } label:{Text("Quelle")}.fixedSize()
                Button { lib.discover(); if let f=lib.folder { lib.load(f) } } label:{Image(systemName:"arrow.clockwise")}.help("Neu laden").keyboardShortcut("r")
                Spacer()
                TextField("Dateiname suchen",text:$lib.search).textFieldStyle(.roundedBorder).frame(width:164)
                Image(systemName:"square.grid.3x3")
                Slider(value:$zoom,in:150...330).frame(width:88).accessibilityLabel("Vorschaugröße")
            }.padding(16).disabled(lib.importing)
            Divider()
            ZStack {
                Color(nsColor:.underPageBackgroundColor)
                if lib.busy { ProgressView("Karte wird gelesen …") }
                else if list.isEmpty {
                    VStack(spacing:12) {
                        Image(systemName:"photo.stack").font(.system(size:44)).foregroundStyle(.secondary)
                        Text(lib.folder == nil ? "SD-Karte einstecken" : "Keine passenden Aufnahmen").font(.title2.bold())
                        Text("Wähle eine Kamera-Karte oder einen Ordner mit HIF-, HEIF- oder HEIC-Dateien.").foregroundStyle(.secondary)
                        Button("Ordner öffnen …"){lib.choose()}
                    }
                } else {
                    ScrollView {
                        LazyVGrid(columns:[GridItem(.adaptive(minimum:zoom),spacing:14)],spacing:18) {
                            ForEach(list) { shot in Tile(shot:shot) }
                        }.padding(16)
                    }.id(lib.folder)
                }
            }.disabled(lib.importing)
            Divider()
            HStack(spacing:12) {
                if lib.importing {
                    ProgressView(value:Double(lib.completed),total:Double(max(1,lib.total))).frame(width:180)
                    Text("\(lib.completed) von \(lib.total) importiert · Karte eingesteckt lassen")
                    Spacer()
                    Button(lib.cancel ? "Wird gestoppt …" : "Nach diesem Paket stoppen"){lib.cancel=true}.disabled(lib.cancel)
                } else {
                    Button(lib.search.isEmpty ? "Alle auswählen" : "Treffer auswählen") {lib.selected.formUnion(list.filter{!lib.imported.contains($0)})}.disabled(list.isEmpty).keyboardShortcut("a")
                    Button("Auswahl aufheben"){lib.selected=[]}.disabled(lib.selected.isEmpty)
                    Spacer()
                    Text("\(lib.selected.count) ausgewählt").foregroundStyle(.secondary)
                    Button {confirm=true} label:{Label("In Fotos importieren",systemImage:"square.and.arrow.down")}.buttonStyle(.borderedProminent).controlSize(.large).disabled(lib.selected.isEmpty)
                }
            }.padding(14)
        }
        .sheet(isPresented:Binding(get:{lib.focus != nil},set:{if !$0 {lib.focus=nil}})) {Detail().environmentObject(lib)}
        .alert("Originale in Fotos importieren?",isPresented:$confirm) {
            Button("Abbrechen",role:.cancel){}
            Button("Importieren"){lib.send()}
        } message:{
            Text("\(lib.selected.count) ausgewählte Dateien (\(ByteCountFormatter.string(fromByteCount:lib.selected.reduce(Int64(0)){$0+Int64($1.size)},countStyle:.file))) werden unverändert in die Systemfotomediathek kopiert. Die Karte bleibt unverändert. Bereits vorhandene Fotos können doppelt erscheinen. Die Auswahl umfasst auch ausgeblendete Treffer.")
        }
        .alert("Lichtwahl",isPresented:Binding(get:{lib.note != nil},set:{if !$0 {lib.note=nil}})) {Button("OK"){lib.note=nil}} message:{Text(lib.note ?? "")}
    }
}
