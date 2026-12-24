import OSLog
import StoreKit
import UIKit

/// Sells bundles, Remove Ads and gem packs with StoreKit 2. Without a connection there is simply nothing to buy.
/// Debug builds that find no products sell for pretend, so everything can be tried before App Store Connect is set up.
@MainActor
final class Store {
    enum Outcome {
        case purchased, pending, cancelled, failed
    }

    /// Hands out a purchase and saves it. Only then the App Store hears that it has arrived.
    var onDelivery: (ShopProduct, _ transaction: UInt64, _ withGems: Bool) -> Void = { _, _, _ in }
    /// The bundles and Remove Ads that the App Store knows about.
    var onOwned: (Set<String>) -> Void = { _ in }
    /// Runs when prices arrive.
    var onChange: () -> Void = {}

    private(set) var isPretend = false

    private let prefix: String
    private let defaults: UserDefaults
    private let mayPretend: Bool
    private var products: [String: Product] = [:]
    private var updates: Task<Void, Never>?
    private var isLoading = false
    private var isBuying = false
    private let log = Logger(subsystem: "NinjaRift", category: "store")

    init(prefix: String = MonetizationConfig.current.productPrefix, defaults: UserDefaults = .standard, mayPretend: Bool = true) {
        self.prefix = prefix
        self.defaults = defaults
        self.mayPretend = mayPretend
    }

    deinit { updates?.cancel() }

    /// Localized by the App Store. Nil while the product cannot be bought.
    func price(_ product: ShopProduct) -> String? {
        isPretend ? product.examplePrice : products[product.id]?.displayPrice
    }

    func start() {
        guard !prefix.isEmpty, updates == nil else { return }
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "offline") { return }
        #endif
        // Purchases that were approved later, made on another device, cut off by a crash, or refunded.
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                await self?.receive(result)
            }
        }
        Task {
            await load()
            await refreshOwned()
        }
    }

    /// Safe to call often. Tries again after an earlier failure.
    func load() async {
        guard !prefix.isEmpty, products.isEmpty, !isPretend, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let found = try await Product.products(for: ShopProduct.all.map { prefix + $0.id })
            products = Dictionary(found.map { (String($0.id.dropFirst(prefix.count)), $0) }, uniquingKeysWith: { first, _ in first })
            if products.count < ShopProduct.all.count { log.info("The App Store knows \(self.products.count) of \(ShopProduct.all.count) products") }
        } catch {
            log.error("Products did not load: \(error.localizedDescription)")
        }
        #if DEBUG
        isPretend = mayPretend && products.isEmpty
        #endif
        onChange()
    }

    func buy(_ item: ShopProduct, in scene: UIWindowScene?) async -> Outcome {
        guard !isBuying else { return .cancelled }
        isBuying = true
        defer { isBuying = false }
        #if DEBUG
        if isPretend { return pretendToBuy(item) }
        #endif
        guard let product = products[item.id], let scene else { return .failed }
        do {
            switch try await product.purchase(confirmIn: scene) {
            case .success(let result):
                return await receive(result) ? .purchased : .failed
            case .pending:
                return .pending
            case .userCancelled:
                return .cancelled
            @unknown default:
                return .failed
            }
        } catch {
            log.error("Purchase failed: \(error.localizedDescription)")
            return .failed
        }
    }

    /// Asks the App Store for earlier bundles and Remove Ads. Returns how many are owned afterwards.
    func restore() async throws -> Int {
        #if DEBUG
        if isPretend {
            onOwned(pretendReceipts)
            return pretendReceipts.count
        }
        #endif
        try await AppStore.sync()
        return await refreshOwned()
    }

    /// Reads the App Store's signed records. They are kept on the device, so this works offline too.
    @discardableResult
    func refreshOwned() async -> Int {
        guard !isPretend else { return pretendReceipts.count }
        var found: Set<String> = []
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result, transaction.revocationDate == nil, let item = item(transaction.productID), !item.isConsumable {
                found.insert(item.id)
            }
        }
        onOwned(found)
        return found.count
    }

    @discardableResult
    private func receive(_ result: VerificationResult<Transaction>) async -> Bool {
        guard case .verified(let transaction) = result, let item = item(transaction.productID) else {
            log.error("Ignored a transaction that is unknown or not signed by the App Store")
            return false
        }
        if transaction.revocationDate == nil {
            // An old bundle that shows up after a reinstall brings its items back, but not its gems a second time.
            let isFresh = Date().timeIntervalSince(transaction.purchaseDate) < 7 * 24 * 3600
            onDelivery(item, transaction.id, item.isConsumable || isFresh)
        }
        await transaction.finish()
        if !item.isConsumable { await refreshOwned() }
        return transaction.revocationDate == nil
    }

    private func item(_ productID: String) -> ShopProduct? {
        guard productID.hasPrefix(prefix) else { return nil }
        return ShopProduct.all.first { $0.id == productID.dropFirst(prefix.count) }
    }

    // MARK: Pretend store

    private static let receiptKey = "pretendReceipts"
    private var pretendReceipts: Set<String> { Set(defaults.stringArray(forKey: Self.receiptKey) ?? []) }

    #if DEBUG
    private func pretendToBuy(_ item: ShopProduct) -> Outcome {
        if !item.isConsumable {
            guard !pretendReceipts.contains(item.id) else { return .failed }
            defaults.set(Array(pretendReceipts.union([item.id])), forKey: Self.receiptKey)
        }
        onDelivery(item, UInt64.random(in: 1...UInt64.max), true)
        return .purchased
    }
    #endif
}
