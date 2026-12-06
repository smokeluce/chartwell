import Cocoa

// MARK: - Model

struct AddressCandidate {
    let name: String
    let address: String
    let displayName: String
    let city: String
    let category: String
}

enum LookupOutcome {
    case suggestions([AddressCandidate])
    case notEnough
    case failed(String)
}

// MARK: - Provider interface (swap this for another service or platform later)

protocol AddressProvider {
    func search(_ query: String, completion: @escaping ([AddressCandidate]?, String?) -> Void)
}

// MARK: - OpenStreetMap (Nominatim)

final class NominatimProvider: AddressProvider {
    private static let states: [String: String] = [
        "alabama": "AL", "alaska": "AK", "arizona": "AZ", "arkansas": "AR", "california": "CA",
        "colorado": "CO", "connecticut": "CT", "delaware": "DE", "district of columbia": "DC",
        "florida": "FL", "georgia": "GA", "hawaii": "HI", "idaho": "ID", "illinois": "IL",
        "indiana": "IN", "iowa": "IA", "kansas": "KS", "kentucky": "KY", "louisiana": "LA",
        "maine": "ME", "maryland": "MD", "massachusetts": "MA", "michigan": "MI", "minnesota": "MN",
        "mississippi": "MS", "missouri": "MO", "montana": "MT", "nebraska": "NE", "nevada": "NV",
        "new hampshire": "NH", "new jersey": "NJ", "new mexico": "NM", "new york": "NY",
        "north carolina": "NC", "north dakota": "ND", "ohio": "OH", "oklahoma": "OK", "oregon": "OR",
        "pennsylvania": "PA", "rhode island": "RI", "south carolina": "SC", "south dakota": "SD",
        "tennessee": "TN", "texas": "TX", "utah": "UT", "vermont": "VT", "virginia": "VA",
        "washington": "WA", "west virginia": "WV", "wisconsin": "WI", "wyoming": "WY"
    ]

    private func first(_ keys: [String], in d: [String: Any]) -> String {
        for k in keys {
            if let v = d[k] as? String, !v.isEmpty { return v }
        }
        return ""
    }

    func search(_ query: String, completion: @escaping ([AddressCandidate]?, String?) -> Void) {
        guard var comps = URLComponents(string: "https://nominatim.openstreetmap.org/search") else {
            completion(nil, "Could not build the search request.")
            return
        }
        comps.queryItems = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "format", value: "jsonv2"),
            URLQueryItem(name: "addressdetails", value: "1"),
            URLQueryItem(name: "limit", value: "6")
        ]
        guard let url = comps.url else {
            completion(nil, "Could not build the search request.")
            return
        }
        var req = URLRequest(url: url)
        req.setValue("Chartwell/1.0 (+https://github.com/smokeluce/chartwell)", forHTTPHeaderField: "User-Agent")
        req.timeoutInterval = 15

        URLSession.shared.dataTask(with: req) { data, response, error in
            if let error = error {
                completion(nil, error.localizedDescription)
                return
            }
            guard let http = response as? HTTPURLResponse, http.statusCode == 200, let data = data else {
                completion(nil, "The address service returned an unexpected response.")
                return
            }
            guard let raw = try? JSONSerialization.jsonObject(with: data, options: []),
                let items = raw as? [[String: Any]] else {
                completion(nil, "Could not read the address service's response.")
                return
            }
            var out = [AddressCandidate]()
            for item in items {
                guard let addr = item["address"] as? [String: Any] else { continue }
                let road = self.first(["road"], in: addr)
                if road.isEmpty { continue }
                let number = self.first(["house_number"], in: addr)
                let city = self.first(["city", "town", "village", "hamlet", "municipality"], in: addr)
                let state = self.first(["state"], in: addr)
                let abbr = NominatimProvider.states[state.lowercased()] ?? state
                let zip = self.first(["postcode"], in: addr)
                let street = number.isEmpty ? road : number + " " + road
                var parts = [street]
                if !city.isEmpty { parts.append(city) }
                let stateZip = [abbr, zip].filter { !$0.isEmpty }.joined(separator: " ")
                if !stateZip.isEmpty { parts.append(stateZip) }
                let name = (item["name"] as? String) ?? ""
                let display = (item["display_name"] as? String) ?? ""
                let category = (item["category"] as? String) ?? (item["class"] as? String) ?? ""
                out.append(AddressCandidate(name: name, address: parts.joined(separator: ", "),
                                            displayName: display, city: city, category: category))
            }
            completion(out, nil)
        }.resume()
    }
}

// MARK: - Matching rules (independent of the provider)

enum AddressMatcher {
    private static let generic: Set<String> = [
        "department", "dept", "division", "center", "centre", "services", "service", "medicine",
        "clinic", "clinics", "hospital", "health", "medical", "care", "family", "residency", "and",
        "the", "of", "for", "institute", "associates", "group", "office", "unit", "outpatient",
        "inpatient", "emergency", "laboratory", "radiology", "imaging", "therapy", "rehabilitation",
        "physical", "occupational", "orthopedic", "orthopedics", "surgery", "spine", "psychiatry",
        "psychology", "nutrition", "diabetes", "education", "ophthalmology"
    ]

    // Distinctive words from the facility name (for example "mayo", "luther").
    static func tokens(_ facility: String) -> [String] {
        let parts = facility.lowercased().components(separatedBy: CharacterSet.letters.inverted)
        var seen = Set<String>()
        var out = [String]()
        for p in parts where p.count >= 4 && !generic.contains(p) && !seen.contains(p) {
            seen.insert(p)
            out.append(p)
        }
        return out
    }

    // Up to four search strings: specific names first, then the broader distinctive word.
    static func queries(facility: String, location: String) -> [String] {
        let skip = ["department of", "dept", "division of"]
        var segs = facility.components(separatedBy: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        let specific = segs.filter { s in !skip.contains(where: { s.lowercased().hasPrefix($0) }) }
        if !specific.isEmpty { segs = specific }
        let loc = location.trimmingCharacters(in: .whitespaces)
        var list = [String]()
        for s in segs { list.append(loc.isEmpty ? s : s + ", " + loc) }
        if segs.count > 1 {
            list.append(segs.joined(separator: " ") + (loc.isEmpty ? "" : ", " + loc))
        }
        if let word = tokens(facility).first {
            list.append(loc.isEmpty ? word : word + ", " + loc)
        }
        var seen = Set<String>()
        var out = [String]()
        for q in list where !seen.contains(q.lowercased()) {
            seen.insert(q.lowercased())
            out.append(q)
        }
        return Array(out.prefix(4))
    }

    static func qualifies(_ c: AddressCandidate, tokens: [String], city: String) -> Bool {
        if tokens.isEmpty { return false }
        if c.category == "highway" { return false }
        if c.name.isEmpty { return false }
        let hay = c.name.lowercased()
        if !tokens.contains(where: { hay.contains($0) }) { return false }
        let place = (c.displayName + " " + c.city).lowercased()
        if !city.isEmpty && !place.contains(city) { return false }
        return true
    }
}

// MARK: - Orchestration and dialogs

enum AddressFinder {
    static let provider: AddressProvider = NominatimProvider()

    static func confirmConsent() -> Bool {
        if Settings.shared.addressLookupApproved { return true }
        let alert = NSAlert()
        alert.messageText = "Look up this address online?"
        alert.informativeText = "Chartwell will send only the facility name and city to OpenStreetMap's public search service (nominatim.openstreetmap.org). No visit dates, provider names, reasons, or your name are sent, and nothing is sent unless you click the wand.\n\nYou can always type an address by hand instead."
        alert.addButton(withTitle: "Look Up")
        alert.addButton(withTitle: "Cancel")
        alert.showsSuppressionButton = true
        alert.suppressionButton?.title = "Don't ask again"
        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            if alert.suppressionButton?.state == .on {
                Settings.shared.addressLookupApproved = true
            }
            return true
        }
        return false
    }

    static func find(facility: String, location: String, completion: @escaping (LookupOutcome) -> Void) {
        let city = (location.components(separatedBy: ",").first ?? "")
            .trimmingCharacters(in: .whitespaces).lowercased()
        let tokens = AddressMatcher.tokens(facility)
        let queries = AddressMatcher.queries(facility: facility, location: location)
        if tokens.isEmpty || city.isEmpty || queries.isEmpty {
            DispatchQueue.main.async { completion(.notEnough) }
            return
        }
        DispatchQueue.global(qos: .userInitiated).async {
            var lastError: String?
            var anyOK = false
            var collected = [AddressCandidate]()
            var seenAddr = Set<String>()
            for (i, q) in queries.enumerated() {
                if collected.count >= 6 { break }
                if i > 0 { Thread.sleep(forTimeInterval: 1.2) }
                let sem = DispatchSemaphore(value: 0)
                var got: [AddressCandidate]?
                var err: String?
                AddressFinder.provider.search(q) { c, e in
                    got = c
                    err = e
                    sem.signal()
                }
                _ = sem.wait(timeout: .now() + 20)
                if let e = err {
                    lastError = e
                    continue
                }
                anyOK = true
                let good = (got ?? []).filter { AddressMatcher.qualifies($0, tokens: tokens, city: city) }
                for c in good where !seenAddr.contains(c.address.lowercased()) {
                    seenAddr.insert(c.address.lowercased())
                    collected.append(c)
                }
            }
            if !collected.isEmpty {
                let top = Array(collected.prefix(6))
                DispatchQueue.main.async { completion(.suggestions(top)) }
                return
            }
            DispatchQueue.main.async {
                if !anyOK, let e = lastError {
                    completion(.failed(e))
                } else {
                    completion(.notEnough)
                }
            }
        }
    }

    private static func describe(_ c: AddressCandidate) -> String {
        if !c.name.isEmpty { return c.name }
        return String(c.displayName.prefix(110))
    }

    // Content of the suggestion dialog: which facility this is for, then the candidates.
    private static func suggestionAccessory(facility: String, body: String, warning: String) -> NSView {
        let width: CGFloat = 400
        func label(_ text: String, _ font: NSFont, _ color: NSColor, wrap: Bool) -> NSTextField {
            let tf = wrap ? NSTextField(wrappingLabelWithString: text) : NSTextField(labelWithString: text)
            tf.font = font
            tf.textColor = color
            tf.isSelectable = true
            tf.maximumNumberOfLines = 0
            tf.preferredMaxLayoutWidth = width
            tf.translatesAutoresizingMaskIntoConstraints = false
            tf.widthAnchor.constraint(equalToConstant: width).isActive = true
            return tf
        }
        let mono = NSFont.userFixedPitchFont(ofSize: 12) ?? NSFont.systemFont(ofSize: 12)
        let caption = label("ADDRESS FOR", NSFont.systemFont(ofSize: 10), Theme.secondaryText, wrap: false)
        let target = label(facility, mono, Theme.accent, wrap: true)
        let list = label(body, NSFont.systemFont(ofSize: 13), NSColor.labelColor, wrap: true)
        let note = label(warning, NSFont.systemFont(ofSize: 11), Theme.secondaryText, wrap: true)
        let stack = NSStackView(views: [caption, target, list, note])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 6
        stack.setCustomSpacing(14, after: target)
        stack.translatesAutoresizingMaskIntoConstraints = false
        let box = NSView(frame: NSRect(x: 0, y: 0, width: width, height: 10))
        box.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: box.topAnchor),
            stack.leadingAnchor.constraint(equalTo: box.leadingAnchor),
            stack.widthAnchor.constraint(equalToConstant: width)
        ])
        stack.layoutSubtreeIfNeeded()
        box.frame = NSRect(x: 0, y: 0, width: width, height: ceil(stack.fittingSize.height))
        return box
    }

    private static let pageSize = 2

    static func present(_ outcome: LookupOutcome, facility: String, in window: NSWindow?,
                        done: (() -> Void)? = nil,
                        use: @escaping (String) -> Void) {
        AddressFinder.presentPage(outcome, facility: facility, page: 0, in: window, done: done, use: use)
    }

    private static func presentPage(_ outcome: LookupOutcome, facility: String, page: Int, in window: NSWindow?,
                                    done: (() -> Void)?, use: @escaping (String) -> Void) {
        let alert = NSAlert()
        alert.alertStyle = .informational
        var shown = [AddressCandidate]()
        var hasMore = false
        switch outcome {
        case .notEnough:
            alert.messageText = "Not enough information to suggest an address"
            alert.informativeText = "Chartwell couldn't find a confident match for \u{201C}\(facility)\u{201D}. Add the address by hand, or check the facility's website or your visit paperwork."
            alert.addButton(withTitle: "OK")
        case .failed(let message):
            alert.messageText = "Couldn't reach the address service"
            alert.informativeText = message + "\n\nCheck your connection and try again, or type the address by hand."
            alert.addButton(withTitle: "OK")
        case .suggestions(let list):
            let warning = "This comes from OpenStreetMap and may be wrong or out of date. Check it before it goes on a form."
            let start = page * AddressFinder.pageSize
            let end = min(start + AddressFinder.pageSize, list.count)
            shown = Array(list[start..<end])
            hasMore = end < list.count
            if list.count == 1 {
                alert.messageText = "Suggested address"
                alert.accessoryView = AddressFinder.suggestionAccessory(facility: facility, body: "\(list[0].address)\n\nMatched: \(describe(list[0]))", warning: warning)
                alert.addButton(withTitle: "Use This Address")
            } else {
                alert.messageText = page == 0 ? "Possible addresses" : "More possible addresses"
                var lines = [String]()
                for (i, c) in shown.enumerated() {
                    lines.append("\(start + i + 1). \(c.address)  (\(describe(c)))")
                }
                alert.accessoryView = AddressFinder.suggestionAccessory(facility: facility, body: lines.joined(separator: "\n"), warning: warning)
                for i in 0..<shown.count { alert.addButton(withTitle: "Use #\(start + i + 1)") }
            }
            if hasMore {
                let n = min(AddressFinder.pageSize, list.count - end)
                alert.addButton(withTitle: n == 1 ? "Get 1 More Alternative" : "Get \(n) More Alternatives")
            }
            alert.addButton(withTitle: "Cancel")
        }
        let shownNow = shown
        let moreNow = hasMore
        let handle: (NSApplication.ModalResponse) -> Void = { r in
            let idx = r.rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue
            if idx >= 0 && idx < shownNow.count {
                use(shownNow[idx].address)
                done?()
                return
            }
            if moreNow && idx == shownNow.count {
                DispatchQueue.main.async {
                    AddressFinder.presentPage(outcome, facility: facility, page: page + 1, in: window, done: done, use: use)
                }
                return
            }
            done?()
        }
        if let w = window {
            alert.beginSheetModal(for: w, completionHandler: handle)
        } else {
            handle(alert.runModal())
        }
    }
}
