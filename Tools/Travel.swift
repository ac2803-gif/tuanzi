import Foundation

// Keep the playable file self-contained both inside Tuanzi.app and when
// downloaded by itself. The app and browser run exactly the same scripts.
func exportTravel(_ root: URL) throws {
    func read(_ name: String) throws -> String {
        try String(contentsOfFile:"Travel/"+name, encoding:.utf8)
    }
    let sheet = try Data(contentsOf:URL(fileURLWithPath:"Actions.png"))
    let html = try read("Page.html")
        .replacingOccurrences(of:"__ITEMS__",with:read("Items.json"))
        .replacingOccurrences(of:"__TRIP__",with:read("Trip.js"))
        .replacingOccurrences(of:"__SCENERY__",with:read("Scenery.js"))
        .replacingOccurrences(of:"__PLAY__",with:read("Play.js"))
        .replacingOccurrences(of:"__ACTIONS__",with:sheet.base64EncodedString())
    try html.write(to:root.appendingPathComponent("Travel.html"),atomically:true,encoding:.utf8)
}

#if EXPORT_TRAVEL
@main struct TravelExport {
    static func main() throws {
        try exportTravel(URL(fileURLWithPath:FileManager.default.currentDirectoryPath))
    }
}
#endif
