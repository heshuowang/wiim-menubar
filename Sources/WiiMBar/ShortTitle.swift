import Foundation

/// The core of a song title, for tight spaces:
/// "I Want Your Love (2018 Remaster) - Dimitri From Paris Remix" -> "I Want Your Love".
/// Drops anything after " - " and trailing (…) / […] groups. A title that starts
/// with brackets, like "(Don't Fear) The Reaper", keeps them.
func shortTitle(_ title: String) -> String {
    var s = title
    for sep in [" - ", " – ", " — "] {
        if let r = s.range(of: sep), r.lowerBound > s.startIndex {
            s = String(s[..<r.lowerBound])
        }
    }
    while true {
        s = s.trimmingCharacters(in: .whitespaces)
        guard let last = s.last, last == ")" || last == "]" else { break }
        let open: Character = last == ")" ? "(" : "["
        guard let i = s.lastIndex(of: open), i > s.startIndex else { break }
        s = String(s[..<i])
    }
    s = s.trimmingCharacters(in: .whitespaces)
    return s.isEmpty ? title : s
}

/// The first artist: "Daft Punk, Pharrell Williams" -> "Daft Punk".
func firstArtist(_ artist: String) -> String {
    var s = artist
    for sep in [", ", " & ", " feat. ", " ft. ", " featuring ", "; ", " / "] {
        if let r = s.range(of: sep, options: .caseInsensitive), r.lowerBound > s.startIndex {
            s = String(s[..<r.lowerBound])
        }
    }
    s = s.trimmingCharacters(in: .whitespaces)
    return s.isEmpty ? artist : s
}
