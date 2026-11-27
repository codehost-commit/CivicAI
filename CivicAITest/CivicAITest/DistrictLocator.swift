//
//  DistrictLocator.swift
//  CivicAI
//
//  Maps a ZIP code → U.S. congressional district using the Census ZCTA↔CD119
//  relationship file (zip-to-district.txt, pipe-delimited). For a ZIP that
//  spans more than one district we pick the district with the largest land-area
//  overlap (AREALAND_PART), which is the dominant district for that ZIP.
//
//  Parsed once, lazily, and cached — mirrors BillDatabase's load pattern.
//

import Foundation

struct DistrictResult {
    let stateFIPS: String
    let stateAbbr: String
    let stateName: String
    let districtNumber: Int     // 0 == at-large / single-district / delegate

    /// "NY-12" for numbered districts, "Alaska (At-Large)" for single-seat.
    var label: String {
        districtNumber <= 0 ? "\(stateAbbr) (At-Large)" : "\(stateAbbr)-\(districtNumber)"
    }
}

final class DistrictLocator {
    static let shared = DistrictLocator()

    private var zipToCD: [String: String] = [:]   // "10001" → "3612"
    private var loaded = false

    /// True when the relationship file is bundled in the app.
    var isAvailable: Bool {
        Bundle.main.url(forResource: "zip-to-district", withExtension: "txt") != nil
    }

    private func loadIfNeeded() {
        guard !loaded else { return }
        loaded = true
        guard let url = Bundle.main.url(forResource: "zip-to-district", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return }

        var bestLand: [String: Int] = [:]   // zip → largest land-overlap seen
        text.enumerateLines { line, _ in
            let f = line.components(separatedBy: "|")
            guard f.count >= 16 else { return }
            let cd = f[1]            // GEOID_CD119_20  (state FIPS + district)
            let zip = f[8]           // GEOID_ZCTA5_20  (the ZIP / ZCTA)
            guard cd.count == 4, zip.count == 5, Int(zip) != nil else { return }
            let land = Int(f[15]) ?? 0   // AREALAND_PART
            if land > (bestLand[zip] ?? -1) {
                bestLand[zip] = land
                self.zipToCD[zip] = cd
            }
        }
    }

    func lookup(zip: String) -> DistrictResult? {
        loadIfNeeded()
        let z = String(zip.filter(\.isNumber).prefix(5))
        guard z.count == 5, let cd = zipToCD[z] else { return nil }

        let fips = String(cd.prefix(2))
        guard let abbr = Self.fipsToAbbr[fips] else { return nil }

        let rawDistrict = Int(cd.suffix(2)) ?? 0
        // "00" = at-large; 90+ codes (e.g. DC's 98) are delegates → treat at-large.
        let district = rawDistrict >= 90 ? 0 : rawDistrict

        return DistrictResult(stateFIPS: fips,
                              stateAbbr: abbr,
                              stateName: ZIPLocator.name(for: abbr),
                              districtNumber: district)
    }

    /// State/territory FIPS → USPS abbreviation.
    static let fipsToAbbr: [String: String] = [
        "01":"AL","02":"AK","04":"AZ","05":"AR","06":"CA","08":"CO","09":"CT",
        "10":"DE","11":"DC","12":"FL","13":"GA","15":"HI","16":"ID","17":"IL",
        "18":"IN","19":"IA","20":"KS","21":"KY","22":"LA","23":"ME","24":"MD",
        "25":"MA","26":"MI","27":"MN","28":"MS","29":"MO","30":"MT","31":"NE",
        "32":"NV","33":"NH","34":"NJ","35":"NM","36":"NY","37":"NC","38":"ND",
        "39":"OH","40":"OK","41":"OR","42":"PA","44":"RI","45":"SC","46":"SD",
        "47":"TN","48":"TX","49":"UT","50":"VT","51":"VA","53":"WA","54":"WV",
        "55":"WI","56":"WY","60":"AS","66":"GU","69":"MP","72":"PR","78":"VI"
    ]
}
