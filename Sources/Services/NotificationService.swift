import UIKit
import UserNotifications

/// A reminder that this iPhone shows by itself. Nothing is sent to or from a server.
struct Reminder: Equatable {
    enum Kind: String, CaseIterable {
        /// The gems that a cleared stage pays, after a day without playing.
        case gems
        /// The way that is still open, after three days. Then the game stays silent until it is opened again.
        case comeback

        var days: Int {
            switch self {
            case .gems: 1
            case .comeback: 3
            }
        }
        var id: String { "reminder.\(rawValue)" }
    }

    /// Never at night: earlier than this hour waits for the morning, and later than that one for the next.
    static let morning = 10, evening = 21

    let kind: Kind
    let title, body: String
    let date: Date

    /// At least the full number of days after `start`, at the same time of day if that is not at night.
    static func date(_ kind: Kind, after start: Date, calendar: Calendar = .current) -> Date {
        guard let due = calendar.date(byAdding: .day, value: kind.days, to: start) else {
            return start.addingTimeInterval(Double(kind.days) * 86_400)
        }
        let hour = calendar.component(.hour, from: due)
        guard hour < morning || hour >= evening else { return due }
        let dayStart = calendar.startOfDay(for: due)
        let day = hour >= evening ? calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart : dayStart
        return calendar.date(bySettingHour: morning, minute: 0, second: 0, of: day) ?? due
    }
}

/// What iOS says about notifications of this app.
enum ReminderAccess {
    case unasked, refused, allowed
}

/// What the service needs from iOS. The tests have their own.
@MainActor
protocol ReminderCenter {
    func access() async -> ReminderAccess
    /// Shows the question of iOS. It appears only once in the life of an installation.
    func ask() async -> Bool
    /// Replaces a waiting reminder of the same kind.
    func add(_ reminder: Reminder) async
    func cancel(_ kinds: [Reminder.Kind])
    /// Takes reminders that were already shown out of the notification list.
    func clearShown()
}

/// Asks once and softly, remembers the switch, and plans the reminders anew whenever the game is opened or left.
/// Whatever iOS or the player answers, the game goes on.
@MainActor
final class NotificationService {
    private static let wantedKey = "reminders.isWanted", askedKey = "reminders.wasAsked"

    /// Unknown until iOS has answered for the first time.
    private(set) var access: ReminderAccess? {
        didSet { if access != oldValue { onChange() } }
    }
    private(set) var isWanted: Bool {
        didSet {
            defaults.set(isWanted, forKey: Self.wantedKey)
            if isWanted != oldValue { onChange() }
        }
    }
    private var wasAsked: Bool {
        didSet { defaults.set(wasAsked, forKey: Self.askedKey) }
    }
    var onChange: () -> Void = {}
    /// The words of a reminder, which depend on how far the player has come.
    var words: (Reminder.Kind) -> (title: String, body: String) = { _ in ("", "") }

    private let center: ReminderCenter
    private let defaults: UserDefaults
    /// Changes happen one after the other, so an older plan never replaces a newer one.
    private var work: Task<Void, Never>?

    init(center: ReminderCenter? = nil, defaults: UserDefaults = .standard) {
        self.center = center ?? SystemReminders()
        self.defaults = defaults
        isWanted = defaults.bool(forKey: Self.wantedKey)
        wasAsked = defaults.bool(forKey: Self.askedKey)
    }

    /// What the switch in the menu shows.
    var isOn: Bool { isWanted && access == .allowed }
    /// The game's own question comes once, and only while iOS has not been asked either.
    var shouldAsk: Bool { access == .unasked && !wasAsked }

    /// The time without playing starts again now.
    @discardableResult
    func renew(from now: Date = .now) -> Task<Void, Never> {
        let before = work
        let next = Task {
            await before?.value
            await plan(from: now)
        }
        work = next
        return next
    }

    /// Asks iOS if that has not happened yet, and turns the reminders on if it allows them.
    func turnOn() async {
        wasAsked = true
        isWanted = await center.ask()
        await renew().value
    }

    func turnOff() {
        wasAsked = true
        isWanted = false
        renew()
    }

    /// "Not now" is an answer: the game does not ask again by itself.
    func decline() { wasAsked = true }

    /// The player is on the way to the settings of iOS. The switch shows on as soon as they allow it there.
    func waitForSettings() { isWanted = true }

    private func plan(from now: Date) async {
        access = await center.access()
        center.clearShown()
        guard isOn else {
            center.cancel(Reminder.Kind.allCases)
            return
        }
        for kind in Reminder.Kind.allCases {
            let text = words(kind)
            await center.add(Reminder(kind: kind, title: text.title, body: text.body, date: Reminder.date(kind, after: now)))
        }
    }
}

/// The notifications of iOS.
struct SystemReminders: ReminderCenter {
    private var center: UNUserNotificationCenter { .current() }

    func access() async -> ReminderAccess {
        switch await center.notificationSettings().authorizationStatus {
        case .notDetermined: .unasked
        case .denied: .refused
        case .authorized, .provisional, .ephemeral: .allowed
        @unknown default: .refused
        }
    }

    func ask() async -> Bool { (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false }

    func add(_ reminder: Reminder) async {
        let content = UNMutableNotificationContent()
        content.title = reminder.title
        content.body = reminder.body
        content.sound = .default
        // Without a reminder the game still works, so a failure is only left out.
        try? await center.add(UNNotificationRequest(identifier: reminder.kind.id, content: content, trigger: trigger(reminder)))
    }

    private func trigger(_ reminder: Reminder) -> UNNotificationTrigger {
        #if DEBUG
        // For tests: `-remindAfter 10` shows the first one after ten seconds and the next one after thirty.
        let seconds = UserDefaults.standard.double(forKey: "remindAfter")
        if seconds > 0 { return UNTimeIntervalNotificationTrigger(timeInterval: seconds * Double(reminder.kind.days), repeats: false) }
        #endif
        let date = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: reminder.date)
        return UNCalendarNotificationTrigger(dateMatching: date, repeats: false)
    }

    func cancel(_ kinds: [Reminder.Kind]) { center.removePendingNotificationRequests(withIdentifiers: kinds.map(\.id)) }

    func clearShown() { center.removeDeliveredNotifications(withIdentifiers: Reminder.Kind.allCases.map(\.id)) }
}
