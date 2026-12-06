import Foundation

struct ImposterWord: Codable, Hashable {
    let word: String
    let hint: String
}

struct ImposterCategory: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let emoji: String
    let words: [ImposterWord]
    var isAdult: Bool { WordData.adultIDs.contains(id) }
}

struct CharadesCategory: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let emoji: String
    let color: String
    let words: [String]
    var isAdult: Bool { WordData.adultIDs.contains(id) }
}

enum WordData {
    /// 18+ rubrieken: nooit standaard aan, niet in willekeurig of in de mix.
    static let adultIDs: Set<String> = ["volwassenen", "ondeugend"]

    static let imposterCategories: [ImposterCategory] = {
        let files = ["imposter_a", "imposter_b", "imposter_c", "imposter_d"]
        return files.flatMap { load([ImposterCategory].self, file: $0) ?? [] }
    }()

    static let charadesCategories: [CharadesCategory] = load([CharadesCategory].self, file: "charades") ?? []

    static let charadesMix = CharadesCategory(
        id: "mix", name: "Alles door elkaar", emoji: "🎲", color: "#5B3FD9",
        words: Array(Set(charadesCategories.filter { !$0.isAdult }.flatMap(\.words))).sorted()
    )

    private static func load<T: Decodable>(_ type: T.Type, file: String) -> T? {
        guard let data = WordStore.data(for: file) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
}

/// Woordenlijsten via de lucht bijwerken. De app haalt bij het opstarten `wordlists.json` op uit de
/// GitHub-repo. Is het versienummer hoger dan wat de app heeft, dan worden de lijsten gedownload,
/// gecontroleerd en bewaard; ze gelden vanaf de volgende keer dat de app start.
enum WordStore {
    static let files = ["imposter_a", "imposter_b", "imposter_c", "imposter_d", "charades"]
    private static let remoteBase = URL(string: "https://raw.githubusercontent.com/Tygo-lex/vimposter/HEAD/Vimposter/Resources/")!
    private static let manifestName = "wordlists"

    private struct Manifest: Codable { let version: Int }

    private static var cacheDirectory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("wordlists", isDirectory: true)
    }

    private static func version(in data: Data?) -> Int? {
        data.flatMap { try? JSONDecoder().decode(Manifest.self, from: $0) }?.version
    }

    static var bundledVersion: Int {
        version(in: Bundle.main.url(forResource: manifestName, withExtension: "json").flatMap { try? Data(contentsOf: $0) }) ?? 0
    }

    static var cachedVersion: Int? {
        version(in: try? Data(contentsOf: cacheDirectory.appendingPathComponent("\(manifestName).json")))
    }

    /// Eén keer bepaald bij het opstarten: de gedownloade lijsten gebruiken als ze nieuwer zijn dan de ingebouwde.
    private static let useCache: Bool = (cachedVersion ?? -1) > bundledVersion

    /// Versie die nu in gebruik is.
    static var activeVersion: Int { useCache ? (cachedVersion ?? bundledVersion) : bundledVersion }

    static func data(for file: String) -> Data? {
        if useCache, let data = try? Data(contentsOf: cacheDirectory.appendingPathComponent("\(file).json")) {
            return data
        }
        guard let url = Bundle.main.url(forResource: file, withExtension: "json") else { return nil }
        return try? Data(contentsOf: url)
    }

    /// Kijkt of er nieuwere lijsten zijn en downloadt ze. Fouten worden genegeerd: dan blijft alles zoals het was.
    static func checkForUpdates() async {
        let session = URLSession(configuration: .ephemeral)
        func fetch(_ name: String) async -> Data? {
            var request = URLRequest(url: remoteBase.appendingPathComponent("\(name).json"))
            request.cachePolicy = .reloadIgnoringLocalCacheData
            request.timeoutInterval = 20
            guard let (data, response) = try? await session.data(for: request),
                  (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
            return data
        }

        guard let manifest = await fetch(manifestName), let remote = version(in: manifest),
              remote > max(bundledVersion, cachedVersion ?? 0) else { return }

        var downloaded: [String: Data] = [:]
        for file in files {
            guard let data = await fetch(file), isValid(data, file: file) else { return }
            downloaded[file] = data
        }

        let fm = FileManager.default
        let staging = fm.temporaryDirectory.appendingPathComponent("wordlists-\(UUID().uuidString)", isDirectory: true)
        do {
            try fm.createDirectory(at: staging, withIntermediateDirectories: true)
            for (file, data) in downloaded {
                try data.write(to: staging.appendingPathComponent("\(file).json"))
            }
            try manifest.write(to: staging.appendingPathComponent("\(manifestName).json"))
            try fm.createDirectory(at: cacheDirectory.deletingLastPathComponent(), withIntermediateDirectories: true)
            if fm.fileExists(atPath: cacheDirectory.path) {
                _ = try fm.replaceItemAt(cacheDirectory, withItemAt: staging)
            } else {
                try fm.moveItem(at: staging, to: cacheDirectory)
            }
        } catch {
            try? fm.removeItem(at: staging)
        }
    }

    /// Een lijst is alleen goed als hij te lezen is en elke rubriek woorden heeft.
    private static func isValid(_ data: Data, file: String) -> Bool {
        let decoder = JSONDecoder()
        if file == "charades" {
            guard let cats = try? decoder.decode([CharadesCategory].self, from: data) else { return false }
            return !cats.isEmpty && cats.allSatisfy { !$0.words.isEmpty }
        }
        guard let cats = try? decoder.decode([ImposterCategory].self, from: data) else { return false }
        return !cats.isEmpty && cats.allSatisfy { cat in cat.words.count >= 10 }
    }
}
