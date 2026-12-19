import Foundation
import Combine

@MainActor
final class SourceStore: ObservableObject {
    @Published var sources: [SourceEntry] = []
    @Published var apps: [AppEntry] = []
    @Published var isLoading = false
    @Published var message: String?

    private let key = "sbx.sources.v2"
    private let builtin = "https://cdn.jsdelivr.net/gh/Jonny-Zhou/Source@release/apps.json"
    private let popular = "https://cdn.jsdelivr.net/gh/vaeann/AltSource@main/apps-all.json"

    init() { load() }

    func load() {
        if let d = UserDefaults.standard.data(forKey: key),
           let arr = try? JSONDecoder().decode([SourceEntry].self, from: d) {
            sources = arr
        } else {
            sources = [
                SourceEntry(name: "Jonny's Apps", url: builtin),
                SourceEntry(name: "热门软件合集", url: popular)
            ]
            save()
        }
    }

    func save() {
        if let d = try? JSONEncoder().encode(sources) {
            UserDefaults.standard.set(d, forKey: key)
        }
    }

    func add(name: String, url: String) {
        var n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let u = url.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !u.isEmpty, URL(string: u) != nil else { message = "地址无效"; return }
        if n.isEmpty { n = URL(string: u)?.host ?? "新源" }
        sources.append(SourceEntry(name: n, url: u))
        save()
    }

    func remove(at offsets: IndexSet) {
        for i in offsets.sorted(by: >) where i < sources.count {
            sources.remove(at: i)
        }
        save()
    }

    func refresh() async {
        guard !sources.isEmpty else { return }
        isLoading = true
        message = nil
        var all: [AppEntry] = []
        var errs: [String] = []
        var seen = Set<String>()
        for s in sources {
            do {
                let list = try await Self.fetch(url: s.url)
                for a in list where seen.insert(a.bundleIdentifier).inserted {
                    all.append(a)
                }
            } catch {
                errs.append("\(s.name): \(error.localizedDescription)")
            }
        }
        apps = all.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        if !errs.isEmpty { message = errs.joined(separator: "\n") }
        isLoading = false
    }

    static func fetch(url: String) async throws -> [AppEntry] {
        do {
            return try await fetchOnce(url: url)
        } catch {
            if url.contains("raw.githubusercontent.com"),
               let alt = URL(string: "https://gh-proxy.com/" + url) {
                return try await fetchOnce(url: alt.absoluteString)
            }
            throw error
        }
    }

    static func fetchOnce(url: String) async throws -> [AppEntry] {
        guard let u = URL(string: url) else { throw URLError(.badURL) }
        var req = URLRequest(url: u)
        req.timeoutInterval = 30
        req.cachePolicy = .reloadIgnoringLocalCacheData
        req.setValue("SBX/1.0 (iOS)", forHTTPHeaderField: "User-Agent")
        let (data, resp) = try await URLSession.shared.data(for: req)
        if let h = resp as? HTTPURLResponse, h.statusCode >= 400 {
            throw NSError(domain: "SBX", code: h.statusCode, userInfo: [NSLocalizedDescriptionKey: h.statusCode == 404 ? "HTTP 404（源文件不存在，检查路径）" : "HTTP \(h.statusCode)"])
        }
        let file = try JSONDecoder().decode(SourceFile.self, from: data)
        return file.entries
    }
}
