import Foundation
@main struct Check {
 static func main() throws {
    let list=try Shot.scan(URL(fileURLWithPath:CommandLine.arguments[1]))
    print(list.count,DayGroup.groups(list).map{($0.title,$0.items.count)})
    guard list.count>=3 else {return}
    let n=list.count/2
    let s=Sections(list,[list[n],list.last!])
    precondition(s.boundary==n && s.archive.flatMap(\.items).first==list[n])
    precondition(s.recent.flatMap(\.items)+s.archive.flatMap(\.items)==list)
    precondition(Sections(list,[]).archive.isEmpty && Sections(list,[list[0]]).recent.isEmpty)
    print("EXIF",list.filter{$0.captured != $0.changed}.count,"abweichend, Kapitel OK")
 }
}
