import StoreKitTest
import XCTest
@testable import NinjaRift

/// Gems, clothes, a second chance, and ads that fail. Nothing here may ever hold up the game.
@MainActor
final class ShopTests: XCTestCase {
    private var defaults: UserDefaults!

    override func setUp() async throws {
        defaults = try XCTUnwrap(UserDefaults(suiteName: "ShopTests"))
        defaults.removePersistentDomain(forName: "ShopTests")
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: "ShopTests")
    }

    // MARK: Wallet

    func testItemsCostGemsOnce() {
        var wallet = Wallet()
        XCTAssertFalse(wallet.take(.outfit, "white"))
        XCTAssertEqual(wallet.outfit, "ink")
        wallet.add(500)
        XCTAssertTrue(wallet.take(.outfit, "white"))
        XCTAssertEqual(wallet.gems, 50)
        XCTAssertTrue(wallet.take(.outfit, "ink"))
        XCTAssertTrue(wallet.take(.outfit, "white"), "Bought once, worn as often as you like")
        XCTAssertEqual(wallet.gems, 50)
        XCTAssertFalse(wallet.take(.blade, "nothing"))
    }

    func testStagesPayOnceForEachStar() {
        var wallet = Wallet()
        XCTAssertEqual(wallet.reward(stage: 1, stars: 1), 80)
        XCTAssertEqual(wallet.reward(stage: 1, stars: 3), 50)
        XCTAssertEqual(wallet.reward(stage: 1, stars: 2), 10)
        XCTAssertEqual(wallet.reward(stage: 5, stars: 3), 210)
        XCTAssertEqual(wallet.gems, 350)
    }

    func testAPurchaseArrivesOnceAndARefundTakesItOff() throws {
        var wallet = Wallet()
        let starter = try XCTUnwrap(ShopProduct.all.first { $0.id == "starter" })
        wallet.deliver(starter, transaction: 7)
        wallet.deliver(starter, transaction: 7)
        XCTAssertEqual(wallet.gems, 500)
        XCTAssertEqual(wallet.outfit, "crimson")
        XCTAssertEqual(wallet.blade, "sakura")
        XCTAssertTrue(wallet.hasNoAds)
        wallet.setOwned([])
        XCTAssertEqual(wallet.outfit, "ink")
        XCTAssertFalse(wallet.hasNoAds)
    }

    func testTheWalletIsSavedAndBrokenDataIsANewOne() {
        let store = WalletStore(defaults: defaults)
        var wallet = Wallet()
        wallet.add(700)
        XCTAssertTrue(wallet.take(.outfit, "gold"))
        _ = wallet.reward(stage: 2, stars: 2)
        store.save(wallet)
        XCTAssertEqual(store.load(), wallet)
        defaults.set(Data("{broken".utf8), forKey: "wallet")
        XCTAssertEqual(store.load(), Wallet())
    }

    func testTheCatalogFitsTogether() throws {
        for product in ShopProduct.all {
            if let outfit = product.outfit { XCTAssertTrue(Outfit.all.contains { $0.id == outfit }) }
            if let blade = product.blade { XCTAssertTrue(Blade.all.contains { $0.id == blade }) }
        }
        XCTAssertEqual(GemReward.first.count, LevelLayout.stages.count)
        // The products of the test store are the ones the game asks for.
        let file = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "NinjaRift", withExtension: "storekit"))
        let content = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        let ids = try XCTUnwrap(content["products"] as? [[String: Any]]).compactMap { $0["productID"] as? String }
        XCTAssertEqual(Set(ids), Set(ShopProduct.all.map { MonetizationConfig.current.productPrefix + $0.id }))
    }

    // MARK: A second chance

    /// Runs to the first guard and stands beside it until all hearts are gone.
    private func loseHearts(_ player: PlayerController, offersRevive: Bool) {
        for tick in 0..<60_000 where !player.isDown && player.falls == 0 {
            player.offersRevive = offersRevive
            let enemy = player.enemies[0]
            let isNear = enemy.phase == .standing && abs(enemy.x - player.x) < 60
            let atEdge = player.isGrounded && player.level.solids.contains {
                $0.top == player.y && player.x > $0.right - 20 && player.x < $0.right + 13
            }
            let way: Double = isNear ? 0 : enemy.phase == .standing && enemy.x < player.x ? -1 : 1
            player.step(PlayerInput(steer: way, jump: atEdge || (player.movement == .wallSlide && tick % 6 == 0)))
        }
    }

    func testReviveIsOfferedOnceAndOnlyWhenAsked() {
        let usual = PlayerController(level: .firstStage)
        loseHearts(usual, offersRevive: false)
        XCTAssertFalse(usual.isDown)
        XCTAssertEqual(usual.falls, 1)

        let player = PlayerController(level: .firstStage)
        loseHearts(player, offersRevive: true)
        XCTAssertTrue(player.isDown)
        let x = player.x, time = player.time
        for _ in 0..<50 { player.step(PlayerInput(steer: 1, attack: true)) }
        XCTAssertEqual(player.x, x, "Nothing moves while the question is open")
        XCTAssertEqual(player.time, time)
        player.revive(isGranted: true)
        XCTAssertEqual(player.hearts, player.config.hearts.most)
        XCTAssertEqual(player.x, x)
        loseHearts(player, offersRevive: true)
        XCTAssertFalse(player.isDown, "Once per run")
        XCTAssertEqual(player.falls, 1)

        let declined = PlayerController(level: .firstStage)
        loseHearts(declined, offersRevive: true)
        declined.revive(isGranted: false)
        declined.step(PlayerInput())
        XCTAssertEqual(declined.falls, 1)
        XCTAssertEqual(declined.hearts, declined.config.hearts.most)
    }

    // MARK: Ads

    private final class TestAds: AdProvider {
        var isVideoReady = true, isBreakReady = true, isEarned = true, answers = true
        var videos = 0, breaks = 0
        let needsPrivacyEntry = false
        func start() {}
        func askForConsent(from presenter: UIViewController) {}
        func showPrivacyOptions(from presenter: UIViewController) {}
        func showVideo(from presenter: UIViewController, completion: @escaping (Bool) -> Void) {
            videos += 1
            if answers { completion(isEarned) }
        }
        func showBreak(from presenter: UIViewController, completion: @escaping () -> Void) {
            breaks += 1
            if answers { completion() }
        }
    }

    private func makeGame(_ provider: TestAds?) -> (model: GameModel, view: GameSKView, ads: AdService) {
        let ads = AdService(provider: provider)
        ads.presenter = { UIViewController() }
        let model = GameModel(store: ProgressStore(defaults: defaults), ads: ads, shop: Store(prefix: "", defaults: defaults))
        let view = GameSKView(model: model)
        view.frame = CGRect(x: 0, y: 0, width: 800, height: 390)
        view.layoutIfNeeded()
        return (model, view, ads)
    }

    func testAdsComeOnlyBetweenStagesAndNotTooOften() {
        let provider = TestAds(), (model, view, ads) = makeGame(provider)
        let start = ProcessInfo.processInfo.systemUptime
        ads.now = { start + 1000 }
        withExtendedLifetime(view) {
            for clear in 1...2 {
                model.open(LevelLayout.stages[0])
                model.finish(PlayerController(level: LevelLayout.stages[0]))
                model.restart()
                XCTAssertEqual(provider.breaks, 0, "Never on a restart, clear \(clear)")
            }
            model.finish(PlayerController(level: LevelLayout.stages[0]))
            model.goOn()
            XCTAssertEqual(provider.breaks, 1)
            XCTAssertEqual(model.level.stage?.number, 2)
            for _ in 0..<3 {
                model.finish(PlayerController(level: LevelLayout.stages[0]))
                model.leaveResult()
                model.open(LevelLayout.stages[0])
            }
            XCTAssertEqual(provider.breaks, 1, "At most every three minutes")
            ads.now = { start + 2000 }
            model.open(.chainTest)
            model.showMenu()
            XCTAssertEqual(provider.breaks, 1, "Never around the chain test")
            model.shop.onOwned(["noads"])
            model.open(LevelLayout.stages[0])
            model.finish(PlayerController(level: LevelLayout.stages[0]))
            model.goOn()
            XCTAssertEqual(provider.breaks, 1, "Remove Ads")
            XCTAssertEqual(model.level.stage?.number, 2)
        }
    }

    func testAnAdThatNeverAnswersDoesNotHoldTheGame() {
        let provider = TestAds(), (model, view, ads) = makeGame(provider)
        provider.answers = false
        let start = ProcessInfo.processInfo.systemUptime
        ads.now = { start + 1000 }
        withExtendedLifetime(view) {
            ads.stageCleared()
            ads.stageCleared()
            model.open(LevelLayout.stages[0])
            model.finish(PlayerController(level: LevelLayout.stages[0]))
            model.goOn()
            XCTAssertEqual(model.screen, .result)
            provider.isBreakReady = false
            model.goOn()
            XCTAssertEqual(model.level.stage?.number, 2)
        }
    }

    func testDoubleGemsNeedsTheWholeVideoAndWorksOnce() {
        let provider = TestAds(), (model, view, _) = makeGame(provider)
        withExtendedLifetime(view) {
            model.open(LevelLayout.stages[0])
            model.finish(PlayerController(level: LevelLayout.stages[0]))
            let gems = model.wallet.gems
            XCTAssertGreaterThan(gems, 0)
            provider.isEarned = false
            model.doubleGems()
            XCTAssertEqual(model.wallet.gems, gems)
            provider.isEarned = true
            model.doubleGems()
            model.doubleGems()
            XCTAssertEqual(model.wallet.gems, gems * 2)
            XCTAssertEqual(provider.videos, 2)
        }
    }

    /// No ads, no store: everything else still works.
    func testEverythingWorksOffline() {
        let (model, view, ads) = makeGame(nil)
        withExtendedLifetime(view) {
            XCTAssertFalse(ads.isVideoReady)
            model.startServices()
            model.openShop()
            XCTAssertEqual(view.levelScene?.isPreview, true)
            XCTAssertTrue(ShopProduct.all.allSatisfy { model.shop.price($0) == nil })
            for frame in 0..<300 { view.levelScene?.update(Double(frame) / 60) }
            model.take(.outfit, "white", price: 450)
            XCTAssertFalse(model.shopNote.isEmpty)
            model.showMenu()
            XCTAssertEqual(view.levelScene?.isPreview, false)
            for number in 1...5 {
                model.open(LevelLayout.stages[number - 1])
                model.finish(PlayerController(level: LevelLayout.stages[number - 1]))
                XCTAssertEqual(model.screen, .result)
                model.goOn()
            }
            XCTAssertNotNil(model.progress.best[5])
            XCTAssertGreaterThanOrEqual(model.wallet.gems, 460)
        }
    }

    func testTheGiftComesOnceADay() throws {
        let zone = try XCTUnwrap(TimeZone(identifier: "Europe/Istanbul"))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        func time(_ day: Int, _ hour: Int) throws -> Date {
            try XCTUnwrap(calendar.date(from: DateComponents(year: 2027, month: 3, day: day, hour: hour)))
        }
        // A save from before there were gifts opens as it was.
        var wallet = Wallet()
        wallet.add(130)
        let old = try JSONEncoder().encode(wallet)
        XCTAssertFalse(String(decoding: old, as: UTF8.self).contains("giftDay"))
        wallet = try JSONDecoder().decode(Wallet.self, from: old)
        XCTAssertEqual(wallet.gems, 130)

        XCTAssertEqual(wallet.takeGift(at: try time(9, 23), in: zone), 20)
        XCTAssertEqual(wallet.takeGift(at: try time(9, 23), in: zone), 0)
        XCTAssertEqual(wallet.takeGift(at: try time(8, 12), in: zone), 0, "Setting the clock back gives nothing")
        XCTAssertEqual(wallet.takeGift(at: try time(10, 1), in: zone), 20, "A new day begins at midnight")
        XCTAssertEqual(wallet.takeGift(at: try time(20, 9), in: zone), 20, "Missed days are not paid later")
        XCTAssertEqual(wallet.gems, 190)
        wallet = try JSONDecoder().decode(Wallet.self, from: JSONEncoder().encode(wallet))
        XCTAssertFalse(wallet.hasGift(at: try time(20, 22), in: zone), "Remembered")
    }

    func testTheGiftWaitsForTheFirstClear() {
        let (model, view, _) = makeGame(nil)
        withExtendedLifetime(view) {
            XCTAssertFalse(model.hasGift)
            model.takeGift()
            XCTAssertEqual(model.wallet.gems, 0)
            model.open(.firstStage)
            model.finish(PlayerController(level: .firstStage))
            model.leaveResult()
            let gems = model.wallet.gems
            XCTAssertTrue(model.hasGift)
            model.takeGift()
            XCTAssertEqual(model.wallet.gems, gems + 20)
            XCTAssertEqual(model.giftTaken, 20)
            XCTAssertFalse(model.hasGift)
            model.takeGift()
            XCTAssertEqual(model.wallet.gems, gems + 20)
        }
    }

    /// A look at a blade costs nothing, is not saved, and ends with the shop.
    func testThingsCanBeTriedBeforeBuying() {
        let (model, view, _) = makeGame(nil)
        withExtendedLifetime(view) {
            model.openShop()
            for blade in Blade.all where blade.price > 0 {
                model.preview([.blade: blade.id])
                XCTAssertEqual(model.shownBlade.id, blade.id)
                for frame in 0..<120 { view.levelScene?.update(Double(frame) / 60) }
                XCTAssertEqual(view.levelScene?.isIntact, true)
            }
            XCTAssertEqual(model.wallet, Wallet(), "Nothing was bought or put on")
            model.preview([.blade: "gold"])
            XCTAssertEqual(model.shownBlade.id, "crimson", "The second press takes it off")
            model.preview([.outfit: "white", .blade: "azure"])
            model.take(.blade, "gold", price: 600)
            XCTAssertEqual(model.shownBlade.id, "azure", "Too few gems change nothing")
            model.showMenu()
            XCTAssertEqual(model.shownOutfit.id, "ink")
            XCTAssertEqual(model.shownBlade.id, "crimson")
            model.preview([.blade: "gold"])
            XCTAssertTrue(model.tried.isEmpty, "Only in the shop")
            model.openShop()
            model.preview([.outfit: "white", .blade: "azure"])
            model.shop.onDelivery(ShopProduct.all[1], 1, true)
            XCTAssertEqual(model.shownBlade.id, "gold", "What was bought is what shows")
        }
    }

    func testClothesAreWornInTheGame() {
        let (model, view, _) = makeGame(nil)
        withExtendedLifetime(view) {
            model.shop.onDelivery(ShopProduct.all[1], 1, true)
            XCTAssertEqual(model.wallet.wornOutfit.id, "gold")
            for level in LevelLayout.stages + [.chainTest] {
                model.open(level)
                for frame in 0..<120 {
                    if frame % 20 == 0 { view.levelScene?.router.touchBegan(1, x: 750, y: 360, time: Double(frame)) }
                    view.levelScene?.update(Double(frame) / 60)
                }
                XCTAssertEqual(view.levelScene?.isIntact, true)
            }
        }
    }

    // MARK: StoreKit

    /// Xcode's local App Store. No money and no account are involved.
    private func makeSession() throws -> SKTestSession {
        let session = try SKTestSession(configurationFileNamed: "NinjaRift")
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = true
        return session
    }

    private func waitUntil(_ what: String, _ condition: () -> Bool) async throws {
        for _ in 0..<100 {
            if condition() { return }
            try await Task.sleep(for: .milliseconds(200))
        }
        XCTFail("Timed out before \(what)")
    }

    func testBuyingRestoringAndRefunding() async throws {
        let session = try makeSession()
        defer { session.clearTransactions() }
        let store = Store(defaults: defaults, mayPretend: false)
        var wallet = Wallet()
        store.onDelivery = { wallet.deliver($0, transaction: $1, withGems: $2) }
        store.onOwned = { wallet.setOwned($0) }
        store.start()
        try await waitUntil("the prices load") { ShopProduct.all.allSatisfy { store.price($0) != nil } }
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)

        let gems = try XCTUnwrap(ShopProduct.all.first { $0.id == "gems500" })
        for _ in 0..<2 {
            let outcome = await store.buy(gems, in: scene)
            XCTAssertEqual(outcome, .purchased)
        }
        XCTAssertEqual(wallet.gems, 1000, "Gem packs can be bought again")

        let outcome = await store.buy(ShopProduct.all[0], in: scene)
        XCTAssertEqual(outcome, .purchased)
        XCTAssertEqual(wallet.gems, 1500)
        XCTAssertTrue(wallet.hasNoAds)
        XCTAssertEqual(wallet.outfit, "crimson")

        // A new wallet, as after a reinstall.
        wallet = Wallet()
        let count = await store.refreshOwned()
        XCTAssertEqual(count, 1)
        XCTAssertTrue(wallet.has(.outfit, "crimson") && wallet.hasNoAds)
        XCTAssertEqual(wallet.gems, 0, "Restoring brings no gems")

        let bundle = try XCTUnwrap(session.allTransactions().first { $0.productIdentifier.hasSuffix("starter") })
        try session.refundTransaction(identifier: bundle.identifier)
        try await waitUntil("the refund arrives") { !wallet.hasNoAds }
        XCTAssertEqual(wallet.outfit, "ink")
    }

    func testThePretendStoreSellsAndRestores() async throws {
        let store = Store(prefix: "com.example.unknown.", defaults: defaults)
        var wallet = Wallet()
        store.onDelivery = { wallet.deliver($0, transaction: $1, withGems: $2) }
        store.onOwned = { wallet.setOwned($0) }
        await store.load()
        XCTAssertTrue(store.isPretend)
        let outcome = await store.buy(ShopProduct.all[1], in: nil)
        XCTAssertEqual(outcome, .purchased)
        XCTAssertEqual(wallet.gems, 1000)
        wallet = Wallet()
        let count = try await store.restore()
        XCTAssertEqual(count, 1)
        XCTAssertTrue(wallet.has(.blade, "gold"))
        XCTAssertEqual(wallet.gems, 0)
    }
}
