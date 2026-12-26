import SwiftUI
import UIKit

/// Connects the menus with the running level: which level is open, what lies over it, and what has been reached so far.
@MainActor
final class GameModel: ObservableObject {
    enum Screen {
        case menu, pause, result, shop, revive
        /// The one question about reminders, or how to allow them again.
        case remind
    }

    /// What the gate shows after a level.
    struct Result {
        let stage: LevelLayout.Stage?
        let cuts, enemies: Int
        let time: Double
        let points, timeBonus, unhurtBonus, fallCost, score, stars: Int
        let isNewBest: Bool
        /// The gems of this clear, and whether a video has doubled them.
        var gems = 0
        var isDoubled = false
        /// Only for Endless mode.
        var rift: RiftBest?
    }

    /// Nothing while the level is being played.
    @Published private(set) var screen: Screen? = .menu {
        didSet { tuneBed() }
    }
    @Published private(set) var progress: Progress
    @Published private(set) var result: Result?
    private(set) var level: LevelLayout
    /// The view that shows the level.
    weak var view: GameSKView?

    @Published private(set) var isSoundOn: Bool
    @Published private(set) var wallet: Wallet {
        didSet {
            guard wallet != oldValue else { return }
            walletStore.save(wallet)
            dressNinja()
        }
    }
    /// What the ninja beside the shop only tries. Never saved, and over as soon as the shop closes.
    @Published private(set) var tried: [Wallet.Slot: String] = [:] {
        didSet { if tried != oldValue { dressNinja() } }
    }
    /// The gems of the gift that was just taken, until the menu closes.
    @Published private(set) var giftTaken = 0
    /// What the shop says below its tabs.
    @Published private(set) var shopNote = ""
    let ads: AdService
    let shop: Store
    let notifications: NotificationService
    /// What was pressed before the question about reminders came.
    private var afterReminders: (() -> Void)?
    private let walletStore: WalletStore
    private let sounds = SoundPlayer()
    private let store: ProgressStore

    init(
        store: ProgressStore = ProgressStore(), ads: AdService? = nil, shop: Store? = nil, notifications: NotificationService? = nil
    ) {
        self.store = store
        self.ads = ads ?? .standard()
        self.shop = shop ?? Store()
        self.notifications = notifications ?? NotificationService(defaults: store.defaults)
        let walletStore = WalletStore(defaults: store.defaults)
        self.walletStore = walletStore
        wallet = walletStore.load()
        let progress = store.load()
        self.progress = progress
        level = Self.currentStage(progress)
        isSoundOn = store.isSoundOn
        sounds.isOn = store.isSoundOn
        connectShop()
        self.notifications.onChange = { [weak self] in self?.objectWillChange.send() }
        self.notifications.words = { [weak self] in self?.reminderWords($0) ?? ("", "") }
    }

    /// The first stage that is not done yet.
    private static func currentStage(_ progress: Progress) -> LevelLayout {
        LevelLayout.stages.first { $0.stage.map { progress.best[$0.number] == nil } ?? false } ?? .oniStage
    }

    var currentStage: LevelLayout { Self.currentStage(progress) }

    var nextStage: LevelLayout? {
        guard let number = level.stage?.number, number < LevelLayout.stages.count else { return nil }
        return LevelLayout.stages[number]
    }

    // MARK: Sound

    /// Computes the sounds and starts the audio. The app calls it once.
    func prepareSound() {
        tuneBed()
        sounds.prepare()
    }

    func play(_ sound: Sound) { sounds.play(sound) }

    func switchSound() {
        isSoundOn.toggle()
        sounds.isOn = isSoundOn
        store.saveSound(isSoundOn)
        sounds.play(.press)
    }

    private func tuneBed() { sounds.setBed(StageTone.index(of: level), isQuiet: screen != nil) }

    // MARK: What the buttons do

    /// The app came to the front or left it. A run waits in the pause menu, and the time without playing starts again.
    func setAwake(_ isAwake: Bool) {
        if !isAwake { pause() }
        planReminders(isLeaving: !isAwake)
        // A new day may have begun, and with it a new gift.
        if isAwake { objectWillChange.send() }
        sounds.setAwake(isAwake)
    }

    func open(_ level: LevelLayout) {
        self.level = level
        screen = nil
        view?.present(level)
        view?.levelScene?.startRun()
    }

    func restart() {
        screen = nil
        view?.levelScene?.startRun()
    }

    func pause() {
        guard screen == nil, let scene = view?.levelScene, scene.isPlaying else { return }
        scene.isHeld = true
        screen = .pause
    }

    func resume() {
        guard screen == .pause else { return }
        screen = nil
        view?.levelScene?.isHeld = false
    }

    /// Whoever has cleared a stage finds a small gift in the main menu once a day.
    var hasGift: Bool { !progress.best.isEmpty && wallet.hasGift() }

    func takeGift() {
        guard hasGift else { return }
        giftTaken = wallet.takeGift()
    }

    func showMenu() {
        giftTaken = 0
        tried = [:]
        if screen == .shop { view?.present(level) } else { view?.levelScene?.stopRun() }
        screen = .menu
    }

    /// What Return and Space do in a menu: the same as its red button.
    func pressMain() {
        switch screen {
        case .menu: open(currentStage)
        case .pause: resume()
        case .result:
            if nextStage != nil { goOn() } else { restart() }
        case .revive: watchToRevive()
        case .remind: answerReminders(true)
        case .shop, nil: break
        }
    }

    // MARK: At the gate

    func finish(_ player: PlayerController) {
        guard screen == nil else { return }
        let time = player.time - player.clearedTime
        var isNewBest = false
        if let stage = level.stage {
            isNewBest = progress.record(
                stage: stage.number, StageBest(score: player.score, time: time, stars: player.stars)
            )
            store.save(progress)
        }
        // Endless mode gives no gems and shows no ads.
        var rift: RiftBest?
        if level.isEndless {
            let new = RiftBest(distance: player.metres, kills: player.kills, score: player.runScore)
            isNewBest = progress.record(new)
            store.save(progress)
            rift = new
        }
        var gems = 0
        if let stage = level.stage {
            gems = wallet.reward(stage: stage.number, stars: player.stars)
            ads.stageCleared()
        }
        result = Result(
            stage: level.stage, cuts: player.cuts, enemies: player.cuts + player.skipped, time: time,
            points: player.points, timeBonus: player.timeBonus, unhurtBonus: player.unhurtBonus,
            fallCost: player.fallCost, score: player.score, stars: player.stars, isNewBest: isNewBest, gems: gems,
            rift: rift
        )
        screen = .result
    }

    /// To the next stage. Now and then an ad comes first, but whatever happens to it, the stage opens.
    func goOn() {
        guard let nextStage else { return }
        askAboutReminders { [weak self] in
            self?.ads.between { self?.open(nextStage) }
        }
    }

    func leaveResult() {
        guard result?.stage != nil else { return showMenu() }
        askAboutReminders { [weak self] in
            self?.ads.between { self?.showMenu() }
        }
    }

    func doubleGems() {
        guard let result, !result.isDoubled, result.gems > 0 else { return }
        ads.showVideo { [weak self] isEarned in
            guard let self, isEarned, self.result?.isDoubled == false else { return }
            self.result?.isDoubled = true
            self.wallet.add(result.gems)
        }
    }

    // MARK: Reminders

    /// iOS may stop the app a moment after it is left, so it is asked for the time that planning takes.
    private func planReminders(isLeaving: Bool) {
        let planning = notifications.renew()
        guard isLeaving else { return }
        let app = UIApplication.shared
        var time = UIBackgroundTaskIdentifier.invalid
        let end = {
            app.endBackgroundTask(time)
            time = .invalid
        }
        time = app.beginBackgroundTask(expirationHandler: end)
        Task {
            await planning.value
            if time != .invalid { end() }
        }
    }

    /// After the first cleared stage the game asks once whether it may remind. Then `next` goes on, whatever the answer is.
    private func askAboutReminders(then next: @escaping () -> Void) {
        guard result?.stage != nil, notifications.shouldAsk else { return next() }
        afterReminders = next
        screen = .remind
    }

    @discardableResult
    func answerReminders(_ isYes: Bool) -> Task<Void, Never>? {
        guard screen == .remind else { return nil }
        guard isYes else {
            notifications.decline()
            leaveReminders()
            return nil
        }
        if notifications.access == .refused {
            // Only the settings of iOS can allow them again.
            notifications.waitForSettings()
            if let settings = URL(string: UIApplication.openNotificationSettingsURLString) { UIApplication.shared.open(settings) }
            leaveReminders()
            return nil
        }
        return Task {
            await notifications.turnOn()
            leaveReminders()
        }
    }

    private func leaveReminders() {
        guard screen == .remind else { return }
        let next = afterReminders
        afterReminders = nil
        if let next { next() } else { screen = .menu }
    }

    /// The switch in the main menu.
    func switchReminders() {
        if notifications.isOn {
            notifications.turnOff()
        } else if notifications.access == .refused {
            screen = .remind
        } else {
            Task { await notifications.turnOn() }
        }
    }

    private func reminderWords(_ kind: Reminder.Kind) -> (title: String, body: String) {
        switch kind {
        case .gems:
            // After a full day the next gift is there for everyone who has cleared a stage.
            return (L10n.remindGems, progress.best.isEmpty ? L10n.remindGemsHow : L10n.remindGift(GemReward.daily))
        case .comeback:
            guard let stage = currentStage.stage?.number, progress.best[stage] == nil else {
                return (L10n.remindBack, L10n.remindBackDone)
            }
            return (L10n.remindBack, L10n.remindBackHow(L10n.stageName(stage)))
        }
    }

    #if DEBUG
    /// For a picture of the question.
    func showReminderQuestion() { screen = .remind }
    #endif

    // MARK: A second chance

    func offerRevive() {
        guard screen == nil, let scene = view?.levelScene else { return }
        scene.isHeld = true
        screen = .revive
    }

    func watchToRevive() {
        ads.showVideo { [weak self] in self?.answerRevive($0) }
    }

    func answerRevive(_ isGranted: Bool) {
        guard screen == .revive else { return }
        screen = nil
        view?.levelScene?.answerRevive(isGranted)
    }

    // MARK: Shop

    private func connectShop() {
        ads.hasNoAds = { [weak self] in self?.wallet.hasNoAds ?? false }
        ads.onCover = { [weak self] in self?.sounds.setAwake(!$0) }
        shop.onDelivery = { [weak self] in
            self?.wallet.deliver($0, transaction: $1, withGems: $2)
            if $0.outfit != nil || $0.blade != nil { self?.tried = [:] }
        }
        shop.onOwned = { [weak self] in self?.wallet.setOwned($0) }
        shop.onChange = { [weak self] in self?.objectWillChange.send() }
    }

    /// Prices and ads load in the background. The game does not wait for them.
    func startServices() {
        notifications.renew()
        shop.start()
        ads.start()
        ads.menuAppeared()
    }

    func openShop() {
        var room = LevelLayout.firstStage
        room.start = LevelLayout.Spot(x: 230, y: 0)
        shopNote = ""
        screen = .shop
        view?.present(room, isPreview: true)
        view?.levelScene?.startRun()
        Task { await shop.load() }
    }

    func take(_ slot: Wallet.Slot, _ id: String, price: Int) {
        shopNote = ""
        if wallet.take(slot, id) {
            tried[slot] = nil
        } else {
            shopNote = L10n.gemsMissing(price - wallet.gems)
        }
    }

    // MARK: Trying before buying

    var shownOutfit: Outfit { Outfit.all.first { $0.id == tried[.outfit] } ?? wallet.wornOutfit }
    var shownBlade: Blade { Blade.all.first { $0.id == tried[.blade] } ?? wallet.wornBlade }

    func isTrying(_ things: [Wallet.Slot: String]) -> Bool { things.allSatisfy { tried[$0.key] == $0.value } }

    /// Puts things on for a look, or takes them off again. An outfit and a blade can be tried together.
    func preview(_ things: [Wallet.Slot: String]) {
        guard screen == .shop else { return }
        shopNote = ""
        if isTrying(things) {
            tried = tried.filter { things[$0.key] == nil }
        } else {
            tried.merge(things) { $1 }
            view?.levelScene?.swingNow()
        }
    }

    private func dressNinja() { view?.levelScene?.wear(shownOutfit, shownBlade) }

    func buy(_ product: ShopProduct) {
        shopNote = ""
        Task {
            switch await shop.buy(product, in: view?.window?.windowScene) {
            case .purchased, .cancelled: break
            case .pending: shopNote = L10n.storePending
            case .failed: shopNote = L10n.storeFailed
            }
        }
    }

    func restorePurchases() {
        shopNote = ""
        Task {
            do {
                shopNote = try await shop.restore() > 0 ? L10n.restoreDone : L10n.restoreNone
            } catch {
                shopNote = L10n.storeOffline
            }
        }
    }

    func clearShopNote() { shopNote = "" }
}
