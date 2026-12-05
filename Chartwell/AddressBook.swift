import Foundation

final class AddressBook {
    static let shared = AddressBook()
    static let didChange = Notification.Name("AddressBookDidChange")

    private static let storeKey = "facilityAddresses"
    private static let namesKey = "facilityNames"
    private static let verifiedKey = "facilityVerified"
    private static let placesKey = "facilityPlaces"

    private var store: [String: String]
    private var names: [String: String]
    private var verifiedKeys: Set<String>
    private var places: [String: String]

    private init() {
        let d = UserDefaults.standard
        store = (d.dictionary(forKey: AddressBook.storeKey) as? [String: String]) ?? [:]
        names = (d.dictionary(forKey: AddressBook.namesKey) as? [String: String]) ?? [:]
        verifiedKeys = Set((d.array(forKey: AddressBook.verifiedKey) as? [String]) ?? [])
        places = (d.dictionary(forKey: AddressBook.placesKey) as? [String: String]) ?? [:]
    }

    private func trim(_ s: String) -> String {
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func persist(notify: Bool = true) {
        let d = UserDefaults.standard
        d.set(store, forKey: AddressBook.storeKey)
        d.set(names, forKey: AddressBook.namesKey)
        d.set(Array(verifiedKeys), forKey: AddressBook.verifiedKey)
        d.set(places, forKey: AddressBook.placesKey)
        if notify {
            NotificationCenter.default.post(name: AddressBook.didChange, object: nil)
        }
    }

    // MARK: Lookup

    func key(_ facility: String) -> String {
        return trim(facility).lowercased()
    }

    func address(for facility: String) -> String {
        return store[key(facility)] ?? ""
    }

    func resolved(for e: Encounter) -> String {
        let a = address(for: e.facility)
        return a.isEmpty ? e.address : a
    }

    func displayName(forKey k: String) -> String {
        return names[k] ?? k.capitalized
    }

    func isVerified(forKey k: String) -> Bool {
        return verifiedKeys.contains(k)
    }

    var entries: [(key: String, name: String, address: String, verified: Bool)] {
        let list: [(key: String, name: String, address: String, verified: Bool)] = store.map { pair in
            (key: pair.key, name: displayName(forKey: pair.key), address: pair.value,
             verified: verifiedKeys.contains(pair.key))
        }
        return list.sorted { $0.name.lowercased() < $1.name.lowercased() }
    }

    // MARK: Changes

    func setAddress(_ a: String, for facility: String) {
        let k = key(facility)
        names[k] = trim(facility)
        apply(a, forKey: k)
    }

    func setAddress(_ a: String, forKey k: String) {
        apply(a, forKey: k)
    }

    private func apply(_ a: String, forKey k: String) {
        let t = trim(a)
        if t.isEmpty {
            store.removeValue(forKey: k)
            verifiedKeys.remove(k)
        } else {
            if store[k] != t { verifiedKeys.remove(k) }
            store[k] = t
        }
        persist()
    }

    func setVerified(_ v: Bool, forKey k: String) {
        guard store[k] != nil else { return }
        if v { verifiedKeys.insert(k) } else { verifiedKeys.remove(k) }
        persist()
    }

    func removeEntry(forKey k: String) {
        store.removeValue(forKey: k)
        verifiedKeys.remove(k)
        persist()
    }

    func addEntry(name: String, address: String) {
        let k = key(name)
        store[k] = trim(address)
        names[k] = trim(name)
        verifiedKeys.remove(k)
        persist()
    }

    // Give older entries a readable name the first time a file that uses them is loaded.
    func learnNames(_ facilities: [String]) {
        var changed = false
        for f in facilities {
            let k = key(f)
            if store[k] != nil && names[k] == nil {
                names[k] = trim(f)
                changed = true
            }
        }
        if changed { persist(notify: false) }
    }

    func location(forKey k: String) -> String {
        return places[k] ?? ""
    }

    // Remember each facility's city so lookups work without the records file loaded.
    func learnPlaces(_ pairs: [(facility: String, location: String)]) {
        var changed = false
        for p in pairs {
            let k = key(p.facility)
            let loc = trim(p.location)
            if store[k] != nil && !loc.isEmpty && places[k] != loc {
                places[k] = loc
                changed = true
            }
        }
        if changed { persist(notify: false) }
    }

    // MARK: Import / export

    func exportData() -> Data? {
        var list = [[String: Any]]()
        for e in entries {
            list.append(["facility": e.name, "address": e.address, "verified": e.verified])
        }
        let root: [String: Any] = ["format": "chartwell-address-book", "version": 1, "entries": list]
        return try? JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys])
    }

    func importData(_ data: Data) -> (added: Int, updated: Int)? {
        guard let obj = try? JSONSerialization.jsonObject(with: data, options: []),
            let root = obj as? [String: Any],
            (root["format"] as? String) == "chartwell-address-book",
            let list = root["entries"] as? [[String: Any]] else { return nil }
        var added = 0
        var updated = 0
        for item in list {
            guard let name = item["facility"] as? String, let addr = item["address"] as? String else { continue }
            let t = trim(addr)
            if t.isEmpty || trim(name).isEmpty { continue }
            let k = key(name)
            if store[k] == nil {
                added += 1
            } else if store[k] != t {
                updated += 1
            }
            store[k] = t
            names[k] = trim(name)
            if (item["verified"] as? Bool) == true {
                verifiedKeys.insert(k)
            } else {
                verifiedKeys.remove(k)
            }
        }
        persist()
        return (added, updated)
    }
}
