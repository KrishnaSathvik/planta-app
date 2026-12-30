import Foundation
import FoundationModels
import GardenKit

/// On phones that have it, Apple's on-phone language model only works out what a question is about. It never writes the answer: that always comes from checked facts.
enum QuestionReader {
    @Generable struct Meaning { @Guide(description: "What the gardener wants to know", .anyOf(Topic.allCases.map(\.rawValue))) var topic: String
        @Guide(description: "The plant named in the question, in plain English, or an empty string") var plant: String }
    static func read(_ q: String) async -> (Topic, [Plant])? {
        guard case .available = SystemLanguageModel.default.availability else { return nil }
        let s = LanguageModelSession(instructions: "Sort a home gardener’s question. canIGrow: whether a plant grows here. when: planting time. tooLate: a missed date. water: watering. howMany: spacing. soil: how much soil. after: what to plant next. ready: when to pick. pets: safe for pets. wrong: a sick plant. together: good neighbors. sunlight, feed, pot, howLong: days to harvest. thisWeek: jobs to do. away: a trip. plantNow: what to plant today. frost: frost dates. unknown: anything else.")
        guard let m = try? await s.respond(to: q, generating: Meaning.self).content, let t = Topic(rawValue: m.topic), t != .unknown else { return nil }
        let p = m.plant.isEmpty ? [] : Array(Library.shared.search(m.plant).prefix(1)); return (t, p)
    }
}
