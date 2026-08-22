import Foundation

actor ScriptStore {
    static let shared = ScriptStore()

    private let fileManager = FileManager.default
    private var cache: [ScriptDocument] = []
    private var loaded = false

    private var directoryURL: URL {
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return appSupport.appendingPathComponent("Top Notch/Scripts", isDirectory: true)
    }

    private var indexURL: URL {
        directoryURL.appendingPathComponent("index.json")
    }

    func loadScripts() async throws -> [ScriptDocument] {
        if loaded { return cache }
        try ensureDirectory()
        if fileManager.fileExists(atPath: indexURL.path) {
            let data = try Data(contentsOf: indexURL)
            cache = try JSONDecoder().decode([ScriptDocument].self, from: data)
        } else {
            cache = [ScriptDocument.welcome]
            try persist()
        }
        loaded = true
        return cache
    }

    func save(_ script: ScriptDocument) async throws -> ScriptDocument {
        _ = try await loadScripts()
        var updated = script
        updated.updatedAt = .now
        if let index = cache.firstIndex(where: { $0.id == updated.id }) {
            cache[index] = updated
        } else {
            cache.append(updated)
        }
        try persist()
        return updated
    }

    func delete(_ script: ScriptDocument) async throws {
        _ = try await loadScripts()
        cache.removeAll { $0.id == script.id }
        if cache.isEmpty {
            cache = [ScriptDocument.welcome]
        }
        try persist()
    }

    func createNew(title: String = "Untitled Script") async throws -> ScriptDocument {
        let script = ScriptDocument(title: title, body: "")
        return try await save(script)
    }

    private func ensureDirectory() throws {
        if !fileManager.fileExists(atPath: directoryURL.path) {
            try fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        }
    }

    private func persist() throws {
        let data = try JSONEncoder().encode(cache)
        try data.write(to: indexURL, options: .atomic)
    }
}
