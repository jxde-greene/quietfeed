import AppIntents

/// Stage 1 check: does a Shortcuts action work when the app is signed with a
/// free Apple ID? It always returns true. Stage 4 replaces it with the pass check.
struct TestIntent: AppIntent {
    static var title: LocalizedStringResource = "Quietfeed Test"
    static var description = IntentDescription("Always returns Yes. Checks that Quietfeed works with Shortcuts.")
    static var openAppWhenRun = false

    func perform() async throws -> some IntentResult & ReturnsValue<Bool> {
        .result(value: true)
    }
}
