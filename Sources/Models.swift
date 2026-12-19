import Foundation

struct SourceEntry: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var url: String
}

struct Failable<T: Decodable>: Decodable {
    let value: T?
    init(from decoder: Decoder) throws {
        value = try? T(from: decoder)
    }
}

struct SourceFile: Decodable {
    var name: String?
    var identifier: String?
    var apps: [Failable<AppEntry>]?
    var entries: [AppEntry] { (apps ?? []).compactMap { $0.value } }
}

struct AppEntry: Decodable, Identifiable {
    var name: String
    var bundleIdentifier: String
    var developerName: String?
    var subtitle: String?
    var localizedDescription: String?
    var iconURL: String?
    var tintColor: String?
    var category: String?
    var version: String?
    var downloadURL: String?
    var size: Int64?
    var minOSVersion: String?
    var versions: [Failable<VersionEntry>]?

    var id: String { bundleIdentifier }

    var allVersions: [VersionEntry] {
        if let list = versions?.compactMap({ $0.value }), !list.isEmpty { return list }
        if let d = downloadURL {
            return [VersionEntry(version: version, downloadURL: d, size: size, minOSVersion: minOSVersion)]
        }
        return []
    }

    var latest: VersionEntry? { allVersions.first }
}

struct VersionEntry: Decodable, Identifiable {
    var version: String?
    var date: String?
    var localizedDescription: String?
    var downloadURL: String
    var size: Int64?
    var minOSVersion: String?

    var id: String { (version ?? "?") + "|" + downloadURL }
    var displayVersion: String { version ?? "未知版本" }

    enum CodingKeys: String, CodingKey {
        case version, date, localizedDescription, downloadURL, size, minOSVersion
    }

    init(version: String?, date: String? = nil, localizedDescription: String? = nil, downloadURL: String, size: Int64? = nil, minOSVersion: String? = nil) {
        self.version = version
        self.date = date
        self.localizedDescription = localizedDescription
        self.downloadURL = downloadURL
        self.size = size
        self.minOSVersion = minOSVersion
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = try c.decodeIfPresent(String.self, forKey: .version)
        date = try c.decodeIfPresent(String.self, forKey: .date)
        localizedDescription = try c.decodeIfPresent(String.self, forKey: .localizedDescription)
        downloadURL = try c.decodeIfPresent(String.self, forKey: .downloadURL) ?? ""
        size = try c.decodeIfPresent(Int64.self, forKey: .size)
        minOSVersion = try c.decodeIfPresent(String.self, forKey: .minOSVersion)
    }
}
