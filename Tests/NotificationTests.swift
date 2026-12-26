import XCTest
@testable import NinjaRift

/// The reminders: when they come, who is asked, and that a refusal changes nothing else.
@MainActor
final class NotificationTests: XCTestCase {
    private final class FakeCenter: ReminderCenter {
        var state = ReminderAccess.unasked
        var answer = true
        private(set) var questions = 0
        private(set) var waiting: [Reminder.Kind: Reminder] = [:]

        func access() async -> ReminderAccess { state }
        func ask() async -> Bool {
            questions += 1
            if state == .unasked { state = answer ? .allowed : .refused }
            return state == .allowed
        }
        func add(_ reminder: Reminder) async { waiting[reminder.kind] = reminder }
        func cancel(_ kinds: [Reminder.Kind]) { kinds.forEach { waiting[$0] = nil } }
        func clearShown() {}
    }

    private var center: FakeCenter!
    private var defaults: UserDefaults!

    override func setUp() async throws {
        center = FakeCenter()
        defaults = try XCTUnwrap(UserDefaults(suiteName: "reminders"))
        defaults.removePersistentDomain(forName: "reminders")
    }

    private func makeService() -> NotificationService { NotificationService(center: center, defaults: defaults) }

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Istanbul")!
        return calendar
    }

    private func time(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2027, month: 3, day: day, hour: hour, minute: minute))!
    }

    func testRemindersComeByDay() {
        func due(_ kind: Reminder.Kind, _ start: Date) -> Date { Reminder.date(kind, after: start, calendar: calendar) }
        XCTAssertEqual(due(.gems, time(1, 18, 30)), time(2, 18, 30), "The same time a day later")
        XCTAssertEqual(due(.comeback, time(1, 18, 30)), time(4, 18, 30))
        XCTAssertEqual(due(.gems, time(1, 1)), time(2, 10), "Not at one in the night")
        XCTAssertEqual(due(.gems, time(1, 23)), time(3, 10), "Never earlier than a full day")
    }

    func testNothingIsPlannedWithoutPermission() async {
        let service = makeService()
        XCTAssertFalse(service.shouldAsk, "Not before iOS has answered")
        await service.renew().value
        XCTAssertTrue(service.shouldAsk)
        XCTAssertFalse(service.isOn)
        XCTAssertEqual(center.questions, 0, "Opening the game asks nothing")
        XCTAssertTrue(center.waiting.isEmpty)
    }

    func testOpeningTheGameMovesTheReminders() async {
        let service = makeService(), start = Date(timeIntervalSinceReferenceDate: 800_000_000)
        await service.turnOn()
        XCTAssertTrue(service.isOn)
        await service.renew(from: start).value
        XCTAssertEqual(center.waiting.count, 2)
        let first = center.waiting[.gems]?.date
        await service.renew(from: start.addingTimeInterval(86_400)).value
        XCTAssertEqual(center.waiting.count, 2, "Replaced, never piled up")
        XCTAssertEqual(center.waiting[.gems]?.date.timeIntervalSince(first ?? .now) ?? 0, 86_400, accuracy: 3700)
        service.turnOff()
        await service.renew().value
        XCTAssertTrue(center.waiting.isEmpty)
        XCTAssertFalse(makeService().isWanted, "The switch is remembered")
    }

    func testARefusalStaysARefusal() async {
        center.answer = false
        let service = makeService()
        await service.turnOn()
        XCTAssertFalse(service.isOn)
        XCTAssertFalse(service.shouldAsk)
        XCTAssertTrue(center.waiting.isEmpty)
        // Allowed later in the settings of iOS, but not wished for in the game.
        center.state = .allowed
        await service.renew().value
        XCTAssertFalse(service.isOn)
        service.waitForSettings()
        await service.renew().value
        XCTAssertTrue(service.isOn)
        XCTAssertEqual(center.waiting.count, 2)
    }

    func testNotNowIsNotAskedAgain() async {
        let service = makeService()
        await service.renew().value
        service.decline()
        XCTAssertFalse(service.shouldAsk)
        let again = makeService()
        await again.renew().value
        XCTAssertFalse(again.shouldAsk)
        XCTAssertEqual(center.questions, 0)
    }

    /// The question comes between the first result and whatever was pressed there, and both answers lead on.
    func testTheQuestionComesAfterTheFirstClearAndNeverBlocks() async throws {
        for isYes in [false, true] {
            defaults.removePersistentDomain(forName: "reminders")
            center.state = .unasked
            let model = GameModel(
                store: ProgressStore(defaults: defaults), ads: AdService(provider: nil), notifications: makeService()
            )
            let view = GameSKView(model: model)
            view.frame = CGRect(x: 0, y: 0, width: 800, height: 390)
            view.layoutIfNeeded()
            await model.notifications.renew().value
            model.open(.rift)
            model.finish(PlayerController(level: .rift))
            model.leaveResult()
            XCTAssertEqual(model.screen, .menu, "Endless Rift does not ask")
            model.open(.firstStage)
            model.finish(PlayerController(level: .firstStage))
            XCTAssertEqual(model.screen, .result)
            model.goOn()
            XCTAssertEqual(model.screen, .remind)
            await model.answerReminders(isYes)?.value
            XCTAssertNil(model.screen, "The next stage is open")
            XCTAssertEqual(model.level.stage?.number, 2)
            XCTAssertEqual(model.notifications.isOn, isYes)
            model.finish(PlayerController(level: .secondStage))
            model.leaveResult()
            XCTAssertEqual(model.screen, .menu, "Asked once")
        }
    }

    func testTheWordsAreThere() {
        for text in [L10n.gift(20), L10n.giftTaken(20), L10n.remindGift(20)] { XCTAssertTrue(text.contains("20"), text) }
        for key in ["title", "how", "yes", "no", "blocked", "blocked.how", "settings", "on", "off", "gems.title", "gems.body",
                    "comeback.title", "comeback.body", "comeback.done"] {
            XCTAssertNotEqual(L10n.text("remind.\(key)"), "remind.\(key)")
        }
    }
}
