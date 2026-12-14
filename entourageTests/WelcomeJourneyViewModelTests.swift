import XCTest
@testable import entourage

/// Logique pure du parcours de bienvenue : état de chaque étape selon les events de `home/summary`.
/// Les noms d'events sont écrits en dur (contrat backend) pour détecter toute régression de mapping.
final class WelcomeJourneyViewModelTests: XCTestCase {

    private enum Event {
        static let video = "onboarding.resource.welcome_watched"
        static let national = "onboarding.neighborhood.national"
        static let webinar = "onboarding.outing.webinar_or_first_steps"
        static let papotages = "onboarding.outing.papotages"
    }

    private func makeViewModel(events: [String]?) -> WelcomeJourneyViewModel {
        let viewModel = WelcomeJourneyViewModel()
        viewModel.update(with: events, groupCount: 0)
        return viewModel
    }

    private func states(_ viewModel: WelcomeJourneyViewModel) -> [WelcomeJourneyStepType: WelcomeJourneyStepState] {
        Dictionary(uniqueKeysWithValues: viewModel.steps.map { ($0.type, $0.state) })
    }

    // MARK: - Contrat backend

    func testEventNamesMatchBackendContract() {
        XCTAssertEqual(WelcomeJourneyStepType.video.completedEvent, Event.video)
        XCTAssertEqual(WelcomeJourneyStepType.nationalGroups.completedEvent, Event.national)
        XCTAssertEqual(WelcomeJourneyStepType.webinar.completedEvent, Event.webinar)
        XCTAssertEqual(WelcomeJourneyStepType.papotages.completedEvent, Event.papotages)

        XCTAssertEqual(WelcomeJourneyStepType.video.skippedEvent, "onboarding.resource.welcome_watched_skipped")
        XCTAssertEqual(WelcomeJourneyStepType.nationalGroups.skippedEvent, "onboarding.neighborhood.national_skipped")
        XCTAssertEqual(WelcomeJourneyStepType.webinar.skippedEvent, "onboarding.outing.webinar_or_first_steps_skipped")
        XCTAssertEqual(WelcomeJourneyStepType.papotages.skippedEvent, "onboarding.outing.papotages_skipped")
    }

    func testSkipApiStepsMatchBackendContract() {
        XCTAssertEqual(WelcomeJourneyStepType.video.skipApiStep, "welcome_watched")
        XCTAssertEqual(WelcomeJourneyStepType.nationalGroups.skipApiStep, "neighborhood_national")
        XCTAssertEqual(WelcomeJourneyStepType.webinar.skipApiStep, "webinar_or_first_steps")
        XCTAssertEqual(WelcomeJourneyStepType.papotages.skipApiStep, "papotages")
    }

    // MARK: - États

    func testNoEventsMeansEveryStepIsActive() {
        let viewModel = makeViewModel(events: [])

        XCTAssertEqual(viewModel.steps.map(\.type), [.video, .nationalGroups, .webinar, .papotages])
        XCTAssertTrue(viewModel.steps.allSatisfy { $0.state == .active })
        XCTAssertEqual(viewModel.completedCount, 0)
        XCTAssertFalse(viewModel.shouldCelebrate)
    }

    func testNilEventsBehaveLikeEmpty() {
        let viewModel = makeViewModel(events: nil)
        XCTAssertTrue(viewModel.steps.allSatisfy { $0.state == .active })
    }

    func testStepsAreNotLockedByPreviousSteps() {
        // Seule la dernière étape est faite : les trois premières restent accessibles.
        let viewModel = makeViewModel(events: [Event.papotages])
        let result = states(viewModel)

        XCTAssertEqual(result[.video], .active)
        XCTAssertEqual(result[.nationalGroups], .active)
        XCTAssertEqual(result[.webinar], .active)
        XCTAssertEqual(result[.papotages], .completed)
    }

    func testEachSkippedEventMarksOnlyItsOwnStepAsSkipped() {
        let cases: [(skippedEvent: String, type: WelcomeJourneyStepType)] = [
            ("onboarding.resource.welcome_watched_skipped", .video),
            ("onboarding.neighborhood.national_skipped", .nationalGroups),
            ("onboarding.outing.webinar_or_first_steps_skipped", .webinar),
            ("onboarding.outing.papotages_skipped", .papotages)
        ]

        for testCase in cases {
            let result = states(makeViewModel(events: [testCase.skippedEvent]))
            for type in WelcomeJourneyStepType.allCases {
                let expected: WelcomeJourneyStepState = (type == testCase.type) ? .skipped : .active
                XCTAssertEqual(result[type], expected, "\(testCase.skippedEvent) → \(type)")
            }
        }
    }

    func testCompletedWinsOverSkipped() {
        let viewModel = makeViewModel(events: [Event.video, "onboarding.resource.welcome_watched_skipped"])
        XCTAssertEqual(states(viewModel)[.video], .completed)
    }

    func testSkippedStepsAreNotCountedAsCompleted() {
        let viewModel = makeViewModel(events: [Event.video, "onboarding.neighborhood.national_skipped"])

        XCTAssertEqual(viewModel.completedCount, 1)
        XCTAssertEqual(viewModel.skippedCount, 1)
        XCTAssertFalse(viewModel.shouldCelebrate)
    }

    // MARK: - Fin de parcours

    func testJourneyWithASkippedStepDisappearsAndCelebratesOnceEveryStepIsResolved() {
        let viewModel = makeViewModel(events: [
            Event.video, "onboarding.neighborhood.national_skipped", Event.webinar, "onboarding.outing.papotages_skipped"
        ])

        XCTAssertTrue(viewModel.hideEntirely, "Parcours franchi : plus de carrousel sur l'accueil, et pas d'encart")
        XCTAssertTrue(viewModel.shouldCelebrate, "Une étape passée compte comme franchie")
    }

    func testJourneyDisappearsAndCelebratesWhenEveryStepIsDone() {
        let viewModel = makeViewModel(events: [Event.video, Event.national, Event.webinar, Event.papotages])

        XCTAssertTrue(viewModel.hideEntirely)
        XCTAssertTrue(viewModel.shouldCelebrate)
    }

    func testJourneyAlreadyResolvedAtLaunchStillCelebrates() {
        let viewModel = makeViewModel(events: [
            "onboarding.resource.welcome_watched_skipped",
            "onboarding.neighborhood.national_skipped",
            "onboarding.outing.webinar_or_first_steps_skipped",
            "onboarding.outing.papotages_skipped"
        ])

        XCTAssertTrue(viewModel.hideEntirely)
        XCTAssertTrue(viewModel.shouldCelebrate, "Franchi lors d'une session précédente : la fenêtre est due")
    }

    func testNoCelebrationWhileAStepIsStillToDo() {
        let viewModel = makeViewModel(events: [Event.video, Event.national, Event.papotages])

        XCTAssertFalse(viewModel.hideEntirely)
        XCTAssertFalse(viewModel.shouldCelebrate)
    }

    // MARK: - Parcours porté par le backend (`user.onboarding_journey`)

    private func makeViewModel(events: [String]?, journey: OnboardingJourney?) -> WelcomeJourneyViewModel {
        let viewModel = WelcomeJourneyViewModel()
        viewModel.update(with: events, groupCount: 0, journey: journey)
        return viewModel
    }

    private func journey(removed: Bool = false, reason: String? = nil, steps: [String: String]? = nil) -> OnboardingJourney {
        OnboardingJourney(removed: removed, removedReason: reason, steps: steps, doneStepsCount: nil)
    }

    private let allTodo = [
        "welcome_watched": "todo", "neighborhood_national": "todo",
        "webinar_or_first_steps": "todo", "papotages": "todo"
    ]

    func testJourneyDecodesFromSummaryJSON() throws {
        let json = """
        {"removed": true, "removed_reason": "inactivity", "done_steps_count": 1,
         "steps": {"welcome_watched": "done", "papotages": "skipped"}}
        """
        let decoded = try JSONDecoder().decode(OnboardingJourney.self, from: Data(json.utf8))

        XCTAssertTrue(decoded.isRemoved)
        XCTAssertEqual(decoded.removedReason, "inactivity")
        XCTAssertEqual(decoded.doneStepsCount, 1)
        XCTAssertEqual(decoded.steps?["papotages"], "skipped")
    }

    func testJourneyDecodesWithNullReasonAndMissingFields() throws {
        let decoded = try JSONDecoder().decode(OnboardingJourney.self, from: Data(#"{"removed": false, "removed_reason": null}"#.utf8))

        XCTAssertFalse(decoded.isRemoved)
        XCTAssertNil(decoded.removedReason)
        XCTAssertNil(decoded.steps)
    }

    func testStepsFromBackendOverrideEvents() {
        var steps = allTodo
        steps["welcome_watched"] = "done"
        steps["papotages"] = "skipped"
        // Les events disent l'inverse : c'est `steps` qui fait foi.
        let viewModel = makeViewModel(events: [Event.webinar], journey: journey(steps: steps))

        XCTAssertEqual(states(viewModel), [
            .video: .completed, .nationalGroups: .active, .webinar: .active, .papotages: .skipped
        ])
    }

    func testMissingStepKeyFallsBackOnEvents() {
        let viewModel = makeViewModel(events: [Event.national], journey: journey(steps: ["welcome_watched": "todo"]))

        XCTAssertEqual(states(viewModel)[.nationalGroups], .completed)
        XCTAssertEqual(states(viewModel)[.video], .active)
    }

    func testJourneyWithoutStepsFallsBackOnEvents() {
        let viewModel = makeViewModel(events: [Event.video], journey: journey())

        XCTAssertEqual(states(viewModel)[.video], .completed)
        XCTAssertFalse(viewModel.hideEntirely)
    }

    func testBackendRemovedJourneyIsHiddenAtLaunchWhateverTheSteps() {
        let viewModel = WelcomeJourneyViewModel()
        viewModel.update(with: [], groupCount: 0, journey: journey(removed: true, reason: "ceiling", steps: allTodo))

        XCTAssertTrue(viewModel.hideEntirely)
        XCTAssertFalse(viewModel.shouldCelebrate)
    }

    func testBackendRemovalForInactivityOrHiddenHidesAJourneyDisplayedEarlier() {
        for reason in ["inactivity", "ceiling", "hidden"] {
            let viewModel = makeViewModel(events: [], journey: journey(removed: true, reason: reason, steps: allTodo))
            XCTAssertTrue(viewModel.hideEntirely, reason)
            XCTAssertFalse(viewModel.shouldCelebrate, "Retrait « \(reason) » : pas de fenêtre")
        }
    }

    func testNotRemovedJourneyStaysVisible() {
        let viewModel = makeViewModel(events: [], journey: journey(removed: false, steps: allTodo))

        XCTAssertFalse(viewModel.hideEntirely)
        XCTAssertEqual(viewModel.steps.count, 4)
    }

    func testJourneyCompletedByTheBackendCelebratesWhateverTheMix() {
        let done = ["welcome_watched": "done", "neighborhood_national": "done",
                    "webinar_or_first_steps": "done", "papotages": "done"]
        let viewModel = makeViewModel(events: [], journey: journey(removed: true, reason: "completed", steps: done))
        XCTAssertTrue(viewModel.hideEntirely)
        XCTAssertTrue(viewModel.shouldCelebrate)

        let mixed = ["welcome_watched": "done", "neighborhood_national": "done",
                     "webinar_or_first_steps": "skipped", "papotages": "done"]
        let skippedOne = makeViewModel(events: [], journey: journey(removed: true, reason: "completed", steps: mixed))
        XCTAssertTrue(skippedOne.hideEntirely)
        XCTAssertTrue(skippedOne.shouldCelebrate, "Une étape passée : le parcours est quand même terminé")
    }

    func testCelebrationFlagIsPerUserAndMarkedOnce() {
        let defaults = UserDefaults(suiteName: "WelcomeCelebrationFlagTests")!
        defaults.removePersistentDomain(forName: "WelcomeCelebrationFlagTests")

        XCTAssertFalse(WelcomeCelebrationFlag.hasBeenShown(userId: "a", defaults: defaults))
        WelcomeCelebrationFlag.markShown(userId: "a", defaults: defaults)
        XCTAssertTrue(WelcomeCelebrationFlag.hasBeenShown(userId: "a", defaults: defaults))
        XCTAssertFalse(WelcomeCelebrationFlag.hasBeenShown(userId: "b", defaults: defaults), "Une clé par utilisateur")
        XCTAssertFalse(WelcomeCelebrationFlag.hasBeenShown(userId: nil, defaults: defaults))
        XCTAssertEqual(WelcomeCelebrationFlag.key(userId: "a"), "hasShownWelcomeCelebration.a")
    }

    func testAbsentJourneyKeepsTheLocalBehavior() {
        let viewModel = makeViewModel(events: [Event.video], journey: nil)

        XCTAssertFalse(viewModel.hideEntirely)
        XCTAssertEqual(states(viewModel)[.video], .completed)
        XCTAssertEqual(states(viewModel)[.nationalGroups], .active)
    }

    func testMarkingAStepSkippedNeverDowngradesADoneStep() {
        let current = journey(steps: ["welcome_watched": "done", "papotages": "todo"])

        XCTAssertEqual(current.markingSkipped(step: "welcome_watched").steps?["welcome_watched"], "done")
        XCTAssertEqual(current.markingSkipped(step: "papotages").steps?["papotages"], "skipped")
        XCTAssertNil(journey().markingSkipped(step: "papotages").steps)
    }

    // MARK: - Boutons et compteur (EN-9938)

    func testOnlyTheFirstStepToDoGetsTheFilledButton() {
        let viewModel = makeViewModel(events: [Event.video, "onboarding.neighborhood.national_skipped"])

        // `nextStepType` (bouton plein) est la première étape à faire ; les autres étapes à faire ont un bouton en contour.
        XCTAssertEqual(viewModel.nextStepType, .webinar)
        XCTAssertEqual(viewModel.pendingStepTypes, [.webinar, .papotages])
    }

    func testProgressCounterIsPluralizedAndCountsOnlyDoneSteps() {
        func text(_ key: String, _ count: Int) -> String { String(format: key.localized, count, 4) }
        let one = "home_v2_welcome_progress_one", other = "home_v2_welcome_progress_other"
        XCTAssertEqual(makeViewModel(events: []).progressText, text(one, 0), "Singulier pour 0")
        XCTAssertEqual(makeViewModel(events: [Event.video]).progressText, text(one, 1), "Singulier pour 1")
        XCTAssertEqual(makeViewModel(events: [Event.video, Event.national]).progressText, text(other, 2), "Pluriel dès 2")
        // Une étape passée ne compte pas (comme la capsule, qui reste vide).
        XCTAssertEqual(makeViewModel(events: [Event.video, "onboarding.neighborhood.national_skipped"]).progressText, text(one, 1))
    }

    func testEveryStepHasItsNumberWhateverItsState() {
        let viewModel = makeViewModel(events: [Event.video, "onboarding.neighborhood.national_skipped"])

        XCTAssertEqual(viewModel.steps.map(\.numberText), (1...4).map { String(format: "home_v2_welcome_step_number".localized, $0) })
    }
}
