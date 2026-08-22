import Foundation

struct ScriptDocument: Identifiable, Codable, Equatable {
    var id: UUID
    var title: String
    var body: String
    var updatedAt: Date

    init(id: UUID = UUID(), title: String, body: String, updatedAt: Date = .now) {
        self.id = id
        self.title = title
        self.body = body
        self.updatedAt = updatedAt
    }

    static let welcome = ScriptDocument(
        title: "Welcome Script",
        body: """
        Welcome to Top Notch.

        This teleprompter lives next to your camera so you maintain natural eye contact.

        Speak naturally — the text scrolls when you talk and pauses when you pause.

        Hover over the prompter to pause, or click it to hold. Use Shift + arrow keys to nudge scrolling and Command + arrow keys to adjust speed.

        Your scripts stay on this Mac. The prompter is invisible during screen sharing.

        Good luck with your presentation!
        """
    )
}
