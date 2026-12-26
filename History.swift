import Photos
import Foundation

struct Sections {
    let recent:[DayGroup]
    let archive:[DayGroup]
    let boundary:Int
    init(_ list:[Shot],_ done:Set<Shot>) {
        boundary=list.firstIndex(where:{done.contains($0)}) ?? list.count
        recent=DayGroup.groups(Array(list.prefix(boundary)))
        archive=DayGroup.groups(Array(list.dropFirst(boundary)))
    }
}
enum History {
    static func keys()->Set<String> {Set(UserDefaults.standard.stringArray(forKey:"imported-v2") ?? [])}
    static func remember(_ items:Set<Shot>) {
        UserDefaults.standard.set(Array(keys().union(items.map(\.key))),forKey:"imported-v2")
    }
    static func match(_ list:[Shot]) async -> Set<Shot> {
        let byName=Dictionary(grouping:list,by:{$0.name.uppercased()})
        var found=Set<Shot>()
        for day in DayGroup.groups(list) {
            let options=PHFetchOptions()
            let end=Calendar.current.date(byAdding:.day,value:1,to:day.id)!
            options.predicate=NSPredicate(format:"creationDate >= %@ AND creationDate < %@",day.id as NSDate,end as NSDate)
            let images=PHAsset.fetchAssets(with:.image,options:options)
            images.enumerateObjects { asset,_,_ in
                guard let date=asset.creationDate else {return}
                for res in PHAssetResource.assetResources(for:asset) where res.type == .photo {
                    for s in byName[res.originalFilename.uppercased()] ?? [] where abs(date.timeIntervalSince(s.captured)) < 1 {found.insert(s)}
                }
            }
        }
        return found
    }
}
