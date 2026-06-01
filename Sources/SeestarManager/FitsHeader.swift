import Foundation

struct FitsHeader {
    let cards: [String: String]

    static func parse(url: URL) -> FitsHeader? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }

        let blockSize = 2880
        let maxBlocks = 20  // header rarely exceeds this
        var cards: [String: String] = [:]
        var sawEnd = false

        for _ in 0..<maxBlocks {
            guard let block = try? handle.read(upToCount: blockSize),
                  block.count == blockSize,
                  let blockStr = String(data: block, encoding: .ascii)
            else { break }

            let chars = Array(blockStr)
            let cardsPerBlock = blockSize / 80
            for i in 0..<cardsPerBlock {
                let start = i * 80
                let card = String(chars[start..<(start + 80)])
                if card.hasPrefix("END") && card.dropFirst(3).allSatisfy({ $0 == " " }) {
                    sawEnd = true
                    break
                }
                if let (key, value) = parseCard(card) {
                    cards[key] = value
                }
            }
            if sawEnd { break }
        }
        return FitsHeader(cards: cards)
    }

    private static func parseCard(_ card: String) -> (String, String)? {
        // Keyword: chars 0..<8 ; "= " at 8..<10 for value cards.
        guard card.count == 80 else { return nil }
        let chars = Array(card)
        let keyword = String(chars[0..<8]).trimmingCharacters(in: .whitespaces)
        guard !keyword.isEmpty,
              keyword != "COMMENT",
              keyword != "HISTORY",
              chars[8] == "="
        else { return nil }

        var rest = String(chars[9..<80])
        rest = rest.trimmingCharacters(in: .whitespaces)
        if rest.isEmpty { return (keyword, "") }

        // String value: starts with single quote, ends at next single quote.
        if rest.hasPrefix("'") {
            let body = rest.dropFirst()
            if let endQuote = body.firstIndex(of: "'") {
                let raw = String(body[..<endQuote])
                return (keyword, raw.trimmingCharacters(in: .whitespaces))
            }
            return (keyword, String(body))
        }

        // Non-string value: strip inline comment after "/".
        if let slash = rest.firstIndex(of: "/") {
            rest = String(rest[..<slash])
        }
        return (keyword, rest.trimmingCharacters(in: .whitespaces))
    }

    // MARK: - Convenience accessors

    var dateObs: Date? {
        guard var s = cards["DATE-OBS"] else { return nil }
        // FITS DATE-OBS is UTC. Drop fractional seconds for stable parsing.
        if let dot = s.firstIndex(of: ".") { s = String(s[..<dot]) }
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = TimeZone(identifier: "UTC")
        df.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        return df.date(from: s)
    }

    var exposure: Double {
        if let s = cards["EXPTIME"], let v = Double(s) { return v }
        if let s = cards["EXPOSURE"], let v = Double(s) { return v }
        return 0
    }

    var object: String { cards["OBJECT"] ?? "" }
    var filter: String { cards["FILTER"] ?? "" }
    var imageType: String { cards["IMAGETYP"] ?? "" }
    var instrument: String { cards["INSTRUME"] ?? "" }
    var telescope: String { cards["TELESCOP"] ?? "" }
    var creator: String { cards["CREATOR"] ?? "" }
    var gain: Int? { cards["GAIN"].flatMap(Int.init) }
    var ccdTemp: Double? { cards["CCD-TEMP"].flatMap(Double.init) }
    var focalLength: Double? { cards["FOCALLEN"].flatMap(Double.init) }
    var ra: Double? { cards["RA"].flatMap(Double.init) }
    var dec: Double? { cards["DEC"].flatMap(Double.init) }
}
