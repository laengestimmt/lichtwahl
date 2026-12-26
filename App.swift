import SwiftUI

@main struct Lichtwahl: App {
    @StateObject private var library = Library()
    var body: some Scene {
        Window("Lichtwahl",id:"main") {
            Browser().environmentObject(library)
                .frame(minWidth:640,minHeight:520)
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
            large ? Color.black : Color.secondary.opacity(0.12)
            if let bitmap {
                if large { Image(decorative:bitmap,scale:1).resizable().scaledToFit() }
                else { GeometryReader { g in
                    Image(decorative:bitmap,scale:1).resizable().scaledToFill()
                        .frame(width:g.size.width,height:g.size.height).clipped()
                } }
            } else if failed {
                Image(systemName:"exclamationmark.triangle").foregroundStyle(.white)
            } else { ProgressView().controlSize(.small).colorScheme(.dark) }
        }.task(id:shot) {
            failed=false; bitmap=nil
            let result = await Thumbnails.shared.load(shot,large:large)
            if !Task.isCancelled { bitmap=result; failed=result == nil }
        }
    }
}

struct Tile: View {
    @EnvironmentObject var lib:Library
    let shot:Shot
    var body: some View {
        let picked=lib.selected.contains(shot)
        let done=lib.imported.contains(shot)
        Color.clear.aspectRatio(1,contentMode:.fit)
            .overlay {Picture(shot:shot)}
            .clipShape(RoundedRectangle(cornerRadius:2))
            .overlay(alignment:.bottomTrailing) {
                if picked || done {
                    Image(systemName:done ? "checkmark.seal.fill" : "checkmark.circle.fill")
                        .font(.system(size:20,weight:.semibold)).symbolRenderingMode(.palette)
                        .foregroundStyle(.white,done ? Color.secondary : Color.green)
                        .background(.black.opacity(0.18),in:Circle()).shadow(radius:2).padding(6)
                }
            }
            .overlay { if picked {RoundedRectangle(cornerRadius:2).strokeBorder(Color.green,lineWidth:4)} }
            .contentShape(Rectangle())
            .onTapGesture(count:2) { lib.cursor=shot; lib.focus=shot }
            .onTapGesture { lib.cursor=shot; lib.toggle(shot) }
            .accessibilityElement(children:.ignore).accessibilityLabel(shot.name)
            .accessibilityValue(done ? "Importiert" : picked ? "Ausgewählt" : "Nicht ausgewählt")
            .accessibilityAddTraits(.isButton).accessibilityAction {lib.cursor=shot;lib.toggle(shot)}
    }
}

struct Gallery: View {
    @EnvironmentObject var lib:Library
    @AppStorage("columns") var columns=5
    @State private var initial:Int?
    @State private var pinchScale: CGFloat = 1
    @State private var compensation: CGFloat = 1
    @State private var pivot: UnitPoint = .center
    @GestureState private var pinching = false
    @State private var pointed:Shot?
    @State private var zoomTarget:Shot?

    @State private var keys:Any?
    @Environment(\.accessibilityReduceMotion) var reduce
    var motion: Animation? {reduce ? nil : .smooth(duration:0.20)}
    func settleZoom() {
        guard initial != nil else {return}
        initial=nil; zoomTarget=nil
        withAnimation(motion) {pinchScale=1; compensation=1}
    }
    @ViewBuilder func days(_ groups:[DayGroup])->some View {
        ForEach(groups) { day in
            Section {
                ForEach(day.items) { shot in
                    Tile(shot:shot).id(shot.id)
                        .onHover { over in
                            if over {pointed=shot} else if pointed==shot {pointed=nil}
                        }
                }
            } header: {
                Text(day.title).font(.system(size:21,weight:.bold)).frame(maxWidth:.infinity,alignment:.leading)
                    .padding(.horizontal,15).padding(.top,16).padding(.bottom,8)
            }
        }
    }
    func resize(_ count:Int,_ proxy:ScrollViewProxy) {
        let n=min(14,max(2,count))
        guard n != columns else {return}
        let anchor=zoomTarget ?? pointed ?? lib.cursor
        withAnimation(motion) {columns=n}
        if let shot=anchor {
            DispatchQueue.main.async {
                withAnimation(motion){proxy.scrollTo(shot.id,anchor:nil)}
            }
        }
    }
    var body:some View {
        ScrollViewReader { proxy in
            ZStack {
                ScrollView {
                    LazyVGrid(columns:Array(repeating:GridItem(.flexible(minimum:1),spacing:2),count:columns),spacing:2) {
                        days(lib.sections.recent)
                        if !lib.sections.archive.isEmpty {
                            Section { Color.clear.frame(height:0) } header: {
                                Button {
                                    withAnimation(motion) {
                                        lib.expanded.toggle()
                                        if !lib.expanded {
                                            lib.selected.formIntersection(lib.visible)
                                            if let c=lib.cursor,!lib.visible.contains(c) {lib.cursor=nil}
                                        }
                                    }
                                } label:{
                                    HStack(spacing:9) {
                                        Image(systemName:"chevron.right").rotationEffect(.degrees(lib.expanded ? 90 : 0)).font(.headline)
                                        Text("Letzter Import und ältere Aufnahmen").font(.title3.bold())
                                        Spacer()
                                        Text("\(lib.shots.count-lib.sections.boundary)").foregroundStyle(.secondary)
                                    }.padding(16).background(Color.secondary.opacity(0.08)).contentShape(Rectangle())
                                }.buttonStyle(.plain).padding(.top,14)
                            }
                            if lib.expanded { days(lib.sections.archive) }
                        }
                    }.padding(.bottom,14)
                }
                // Track the fingers at full resolution. Only the reflow into new rows
                // is animated. An inverse scale keeps the apparent tile size continuous.
                .scaleEffect(pinchScale * compensation, anchor:pivot)
                .clipped()
                .simultaneousGesture(MagnifyGesture(minimumScaleDelta:0.001)
                    .updating($pinching) { _,state,_ in state=true }
                    .onChanged { v in
                        guard lib.focus==nil else {return}
                        if initial==nil {
                            initial=columns
                            zoomTarget=pointed
                            pivot=v.startAnchor
                        }
                        let base=CGFloat(initial ?? columns)
                        let scale=min(base/2,max(base/14,v.magnification))
                        var txn=Transaction(animation:nil)
                        txn.disablesAnimations=true
                        withTransaction(txn) {pinchScale=scale}
                        let desired=base/scale
                        // Hysteresis prevents oscillation at a column boundary.
                        if abs(desired-CGFloat(columns)) > 0.55 {
                            let next=Int(desired.rounded())
                            withAnimation(reduce ? nil : .smooth(duration:0.16)) {
                                compensation=CGFloat(next)/base
                                columns=next
                            }
                            if let shot=zoomTarget {
                                DispatchQueue.main.async {proxy.scrollTo(shot.id,anchor:nil)}
                            }
                        }
                    }
                    .onEnded { _ in settleZoom() })
                .onChange(of:pinching) { _,active in if !active {settleZoom()} }
                .opacity(lib.focus==nil ? 1:0).allowsHitTesting(lib.focus==nil)
                if let shot=lib.focus {
                    Picture(shot:shot,large:true).id(shot).contentShape(Rectangle())
                        .overlay {
                            if lib.selected.contains(shot) {
                                Rectangle().strokeBorder(Color.green,lineWidth:4).allowsHitTesting(false)
                            }
                        }
                        .onTapGesture(count:2){lib.focus=nil}
                        .overlay(alignment:.topLeading) {
                            Button {lib.focus=nil} label:{ Image(systemName:"chevron.left").font(.title3.bold()).padding(12).background(.black.opacity(0.5),in:Circle()) }
                                .buttonStyle(.plain).foregroundStyle(.white).padding().help("Zurück zum Raster")
                        }
                        .overlay(alignment:.bottomTrailing) {
                            if lib.selected.contains(shot) || lib.imported.contains(shot) {
                                Image(systemName:"checkmark.circle.fill").symbolRenderingMode(.palette).foregroundStyle(.white,lib.selected.contains(shot) ? Color.green : Color.secondary).font(.title).padding()
                            }
                        }
                }
            }
            .clipped()
            .onChange(of:lib.focus) { old,new in
                if let old,new==nil {proxy.scrollTo(old.id,anchor:nil)}
            }
            .onAppear {
                guard keys==nil else {return}
                keys=NSEvent.addLocalMonitorForEvents(matching:.keyDown){ event in
                    guard !lib.importing,!lib.comparing,let w=event.window,w.isKeyWindow,w.attachedSheet==nil,w.sheetParent==nil,NSApp.modalWindow==nil else {return event}
                    let ch=event.charactersIgnoringModifiers ?? ""
                    if event.modifierFlags.contains(.command) && lib.focus==nil {
                        if ["+","=","-","−"].contains(ch) || [24,27,69,78].contains(event.keyCode) { resize(columns+((["-","−"].contains(ch) || [27,78].contains(event.keyCode)) ? 1 : -1),proxy); return nil }
                        return event
                    }
                    guard event.modifierFlags.intersection([.command,.control,.option]).isEmpty else {return event}
                    if ch=="." {
                        if !event.isARepeat,let shot=lib.focus ?? pointed ?? lib.cursor ?? lib.visible.first {
                            lib.cursor=shot; lib.toggle(shot)
                        }
                        return nil
                    }
                    if lib.focus != nil {
                        switch event.keyCode {
                        case 49,53,36:lib.focus=nil
                        case 123:lib.step(-1)
                        case 124:lib.step(1)
                        default:return event
                        }
                        return nil
                    }
                    return event
                }
            }
            .onDisappear {if let keys {NSEvent.removeMonitor(keys)};keys=nil}
        }
    }
}

struct Browser: View {
    @EnvironmentObject var lib:Library
    @State private var confirm=false
    var body:some View {
        VStack(spacing:0) {
            if lib.busy || lib.comparing {
                ProgressView(lib.busy ? "Aufnahmen lesen …" : "Mit Fotos abgleichen …").frame(maxWidth:.infinity,maxHeight:.infinity)
            } else if lib.shots.isEmpty {
                VStack(spacing:14) {
                    Image(systemName:"sdcard").font(.system(size:42)).foregroundStyle(.secondary)
                    Text(lib.folder==nil ? "Fujifilm-Karte einstecken" : "Keine HIF-Aufnahmen").font(.title2.bold())
                    Button("Ordner öffnen …"){lib.choose()}
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
            } else {
                Gallery().disabled(lib.importing)
            }
            if lib.focus==nil {
                Divider()
                HStack(spacing:14) {
                    if lib.importing {
                        ProgressView(value:Double(lib.completed),total:Double(max(1,lib.total))).frame(width:136)
                        Text("\(lib.completed) von \(lib.total) · Karte eingesteckt lassen")
                        Spacer()
                        Button(lib.cancel ? "Wird gestoppt …" : "Stoppen"){lib.cancel=true}.disabled(lib.cancel)
                    } else {
                        Menu {
                            ForEach(lib.cards,id:\.self) {u in Button(u.deletingLastPathComponent().lastPathComponent){lib.load(u)}}
                            Button("Ordner öffnen …"){lib.choose()}.keyboardShortcut("o")
                            Button("Neu laden"){lib.discover();if let f=lib.folder{lib.load(f)}}.keyboardShortcut("r")
                            Divider()
                            Button("Mit Fotos abgleichen …"){lib.compare()}.disabled(lib.shots.isEmpty || lib.dating)
                        } label:{Label(lib.title,systemImage:"sdcard")}.fixedSize().disabled(lib.comparing)
                        Text("\(lib.shots.count) Aufnahmen").foregroundStyle(.secondary)
                        if lib.dating {ProgressView().controlSize(.small).help("Aufnahmezeiten werden gelesen …")}
                        Spacer()
                        Button(lib.selected.isEmpty ? "Alle auswählen" : "Auswahl aufheben"){
                            if lib.selected.isEmpty {lib.selected=Set(lib.visible).subtracting(lib.imported)}
                            else {lib.selected=[]}
                        }.buttonStyle(.link).disabled(lib.visible.isEmpty || lib.comparing)
                        Button(lib.selected.isEmpty ? "Importieren" : "\(lib.selected.count) importieren"){confirm=true}
                            .buttonStyle(.borderedProminent).disabled(lib.selected.isEmpty || lib.comparing || lib.dating)
                    }
                }.padding(.horizontal,14).frame(height:48)
            }
        }
        .alert("Originale in Fotos importieren?",isPresented:$confirm) {
            Button("Abbrechen",role:.cancel){}
            Button("Importieren"){lib.send()}
        } message:{
            Text("\(lib.selected.count) ausgewählte Dateien werden unverändert in die Systemfotomediathek kopiert. Bereits vorhandene Fotos können doppelt erscheinen.")
        }
        .alert("Lichtwahl",isPresented:Binding(get:{lib.note != nil},set:{if !$0 {lib.note=nil}})) {Button("OK"){lib.note=nil}} message:{Text(lib.note ?? "")}
    }
}
