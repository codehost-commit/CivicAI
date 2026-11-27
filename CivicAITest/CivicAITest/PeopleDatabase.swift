//
//  PeopleDatabase.swift
//  CivicAI
//
//  Loads the current members of Congress from the bundled people.csv and
//  answers "who represents this district?" — the House member for a given
//  state+district plus that state's two senators.
//
//  people.csv columns: people_id,name,first_name,middle_name,last_name,suffix,
//  nickname,party_id,party,role_id,role,district,…  where `role` is "Rep"/"Sen",
//  `party` is "D"/"R"/"I", and `district` is "HD-NY-7", "HD-AK" (at-large),
//  or "SD-NM" (senator).
//

import Foundation

struct Legislator {
    let name: String
    let lastName: String
    let party: Representative.Party
    let isSenator: Bool
    let stateAbbr: String
    let districtNumber: Int?     // nil for senators and at-large reps

    /// Map this CSV record into the app's display model, given the looked-up
    /// district (used for the role subtitle + label).
    func toRepresentative(district d: DistrictResult) -> Representative {
        let label: String = isSenator
            ? d.stateName
            : (districtNumber != nil ? "\(stateAbbr)-\(districtNumber!)" : "\(stateAbbr) (At-Large)")
        let role = isSenator ? "U.S. Senator · \(d.stateName)"
                             : "U.S. Representative · \(label)"
        return Representative(
            name: name, role: role, party: party, committees: [],
            phone: "", website: "", imageURL: nil,
            photoSymbol: "person.crop.circle.fill",
            stateAbbr: stateAbbr, districtNumber: districtNumber,
            lastName: lastName, isSenator: isSenator, districtLabel: label)
    }
}

final class PeopleDatabase {
    static let shared = PeopleDatabase()

    private var all: [Legislator] = []
    private var loaded = false

    var isAvailable: Bool {
        Bundle.main.url(forResource: "people", withExtension: "csv") != nil
    }

    private func loadIfNeeded() {
        guard !loaded else { return }
        loaded = true
        guard let url = Bundle.main.url(forResource: "people", withExtension: "csv"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return }

        let rows = CSV.parse(text)
        guard let header = rows.first else { return }
        var idx: [String: Int] = [:]
        for (i, name) in header.enumerated() { idx[name.trimmingCharacters(in: .whitespaces)] = i }
        func col(_ r: [String], _ name: String) -> String {
            guard let i = idx[name], i < r.count else { return "" }
            return r[i]
        }

        for r in rows.dropFirst() where r.count >= header.count {
            let role = col(r, "role")
            guard role == "Rep" || role == "Sen" else { continue }
            let district = col(r, "district")     // HD-NY-7 / HD-AK / SD-NM
            let parts = district.split(separator: "-").map(String.init)
            guard parts.count >= 2 else { continue }
            let stateAbbr = parts[1]
            let num = parts.count >= 3 ? Int(parts[2]) : nil

            all.append(Legislator(
                name: col(r, "name"),
                lastName: col(r, "last_name"),
                party: Self.party(col(r, "party")),
                isSenator: role == "Sen",
                stateAbbr: stateAbbr,
                districtNumber: num))
        }
    }

    private static func party(_ code: String) -> Representative.Party {
        switch code.uppercased() {
        case "D": return .democrat
        case "R": return .republican
        default:  return .independent
        }
    }

    /// The House member for the district plus the state's two senators.
    func representatives(for d: DistrictResult) -> [Representative] {
        loadIfNeeded()

        let houseMembers = all.filter { !$0.isSenator && $0.stateAbbr == d.stateAbbr }
        let house: Legislator? = {
            if d.districtNumber > 0 {
                return houseMembers.first { $0.districtNumber == d.districtNumber }
                    ?? (houseMembers.count == 1 ? houseMembers.first : nil)
            } else {
                return houseMembers.first { $0.districtNumber == nil }
                    ?? (houseMembers.count == 1 ? houseMembers.first : nil)
            }
        }()

        let senators = all.filter { $0.isSenator && $0.stateAbbr == d.stateAbbr }

        var result: [Representative] = []
        if let house { result.append(house.toRepresentative(district: d)) }
        result.append(contentsOf: senators.map { $0.toRepresentative(district: d) })
        return result
    }
}
