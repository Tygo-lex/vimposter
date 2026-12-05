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
}

struct CharadesCategory: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let emoji: String
    let color: String
    let words: [String]
}

enum WordData {
    static let imposterCategories: [ImposterCategory] = {
        let files = ["imposter_a", "imposter_b", "imposter_c"]
        return files.flatMap { load([ImposterCategory].self, file: $0) ?? [] }
    }()

    static let charadesCategories: [CharadesCategory] = load([CharadesCategory].self, file: "charades") ?? []

    static let charadesMix = CharadesCategory(
        id: "mix", name: "Alles door elkaar", emoji: "🎲", color: "#5B3FD9",
        words: Array(Set(charadesCategories.flatMap(\.words))).sorted()
    )

    private static func load<T: Decodable>(_ type: T.Type, file: String) -> T? {
        guard let url = Bundle.main.url(forResource: file, withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
}
