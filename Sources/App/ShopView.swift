import SwiftUI

/// The shop lies beside the ninja, which wears and swings whatever is chosen.
struct ShopView: View {
    private enum Tab: String, CaseIterable {
        case outfits, blades, bundles, gems
    }

    @ObservedObject var model: GameModel
    @State private var tab = Self.firstTab

    /// Debug builds: `-shop bundles` opens on another tab, for screenshots.
    private static var firstTab: Tab {
        #if DEBUG
        if let tab = UserDefaults.standard.string(forKey: "shop").flatMap(Tab.init) { return tab }
        #endif
        return .outfits
    }

    init(model: GameModel) { self.model = model }

    var body: some View {
        GeometryReader { space in
            HStack(spacing: 0) {
                Spacer(minLength: 0)
                sheet.frame(width: space.size.width * 0.62)
            }
        }
        .padding(.vertical, 6)
    }

    private var sheet: some View {
        VStack(spacing: 8) {
            HStack {
                Button(L10n.back) { model.showMenu() }.buttonStyle(PaperButton())
                Spacer()
                Text(L10n.shop).font(.paper(30, isBold: true)).accessibilityAddTraits(.isHeader)
                Spacer()
                Text(L10n.gems(model.wallet.gems)).font(.paper(20, isBold: true)).foregroundStyle(Color(uiColor: Theme.gem))
                    .lineLimit(1)
            }
            HStack(spacing: 6) {
                ForEach(Tab.allCases, id: \.self) { one in
                    Button {
                        tab = one
                        model.clearShopNote()
                    } label: {
                        Text(L10n.tab(one.rawValue)).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PaperButton(color: tab == one ? Theme.ink : nil))
                    .accessibilityAddTraits(tab == one ? .isSelected : [])
                }
            }
            if !note.isEmpty {
                Text(note).font(.paper(17)).foregroundStyle(Color(uiColor: Theme.deepRed)).multilineTextAlignment(.center)
            }
            ScrollView {
                VStack(spacing: 7) { list }.padding(2)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background {
            TornPaper().fill(Color(uiColor: Theme.torn)).shadow(color: Color(uiColor: Theme.shadow).opacity(0.4), radius: 1, y: 6)
        }
    }

    private var note: String {
        if !model.shopNote.isEmpty { return model.shopNote }
        let isStore = tab == .bundles || tab == .gems
        return isStore && ShopProduct.all.allSatisfy { model.shop.price($0) == nil } ? L10n.storeOffline : ""
    }

    @ViewBuilder
    private var list: some View {
        switch tab {
        case .outfits:
            ForEach(Outfit.all) { item in
                wearable(.outfit, item.id, item.price, L10n.outfit(item.id), [item.body, item.tunic, item.cloak])
            }
        case .blades:
            ForEach(Blade.all) { item in
                wearable(.blade, item.id, item.price, L10n.blade(item.id), [item.streak, item.last, item.steel])
            }
        case .bundles:
            ForEach(ShopProduct.all.filter { !$0.isConsumable }) { product($0) }
            Button { model.restorePurchases() } label: { Text(L10n.restore).frame(maxWidth: .infinity) }.buttonStyle(PaperButton())
            if model.ads.needsPrivacyEntry {
                Button { model.ads.showPrivacyOptions() } label: { Text(L10n.privacy).frame(maxWidth: .infinity) }.buttonStyle(PaperButton())
            }
            testNote
        case .gems:
            ForEach(ShopProduct.all.filter(\.isConsumable)) { product($0) }
            small(L10n.gemsNote)
            testNote
        }
    }

    @ViewBuilder
    private var testNote: some View {
        if model.shop.isPretend { small(L10n.storeTest) }
    }

    private func small(_ text: String) -> some View {
        Text(text).font(.paper(15)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Rows

    private func wearable(_ slot: Wallet.Slot, _ id: String, _ price: Int, _ name: String, _ colors: [UIColor]) -> some View {
        let has = model.wallet.has(slot, id), isWorn = model.wallet.worn(slot) == id
        return row(name, nil, colors) {
            if !has { previewButton(name, [slot: id]) }
            Button { model.take(slot, id, price: price) } label: {
                Text(isWorn ? L10n.worn : has ? L10n.wear : L10n.gems(price)).frame(minWidth: 84)
            }
            .buttonStyle(PaperButton(color: has ? nil : Theme.gem))
            .disabled(isWorn)
            .accessibilityLabel("\(name), \(isWorn ? L10n.worn : has ? L10n.wear : L10n.gems(price))")
        }
    }

    private func product(_ item: ShopProduct) -> some View {
        let has = model.wallet.owned.contains(item.id) || (item.kind == .removeAds && model.wallet.hasNoAds)
        let price = model.shop.price(item)
        return row(L10n.product(item), contents(of: item), colors(of: item)) {
            if item.kind == .bundle, !has { previewButton(L10n.product(item), things(in: item)) }
            Button { model.buy(item) } label: { Text(has ? L10n.owned : price ?? "–").frame(minWidth: 84) }
                .buttonStyle(PaperButton(color: Theme.gem))
                .disabled(has || price == nil)
                .accessibilityLabel("\(L10n.product(item)), \(has ? L10n.owned : price ?? L10n.storeOffline)")
        }
    }

    /// Shows the ninja with it before it is bought. A second press takes it off again.
    private func previewButton(_ name: String, _ things: [Wallet.Slot: String]) -> some View {
        let isOn = model.isTrying(things)
        return Button(L10n.preview) { model.preview(things) }
            .buttonStyle(PaperButton(color: isOn ? Theme.ink : nil))
            .fixedSize()
            .accessibilityLabel(L10n.previewOf(name))
            .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func things(in item: ShopProduct) -> [Wallet.Slot: String] {
        var things: [Wallet.Slot: String] = [:]
        things[.outfit] = item.outfit
        things[.blade] = item.blade
        return things
    }

    private func contents(of item: ShopProduct) -> String? {
        switch item.kind {
        case .gems: return nil
        case .removeAds: return L10n.noAdsHow
        case .bundle:
            let parts = [item.outfit.map(L10n.outfit), item.blade.map(L10n.blade), L10n.gems(item.gems), item.removesAds ? L10n.text("product.noads") : nil]
            return parts.compactMap { $0 }.joined(separator: " + ")
        }
    }

    private func colors(of item: ShopProduct) -> [UIColor] {
        switch item.kind {
        case .gems: return [Theme.gem]
        case .removeAds: return [Theme.red]
        case .bundle:
            return [Outfit.all.first { $0.id == item.outfit }?.cloak, Blade.all.first { $0.id == item.blade }?.streak, Theme.gold].compactMap { $0 }
        }
    }

    private func row(_ name: String, _ how: String?, _ colors: [UIColor], @ViewBuilder action: () -> some View) -> some View {
        HStack(spacing: 10) {
            HStack(spacing: -4) {
                ForEach(colors.indices, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 3).fill(Color(uiColor: colors[index]))
                        .overlay { RoundedRectangle(cornerRadius: 3).stroke(Color(uiColor: Theme.ink), lineWidth: 2) }
                        .frame(width: 20, height: 30)
                }
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(name).font(.paper(19, isBold: true)).lineLimit(2).minimumScaleFactor(0.8)
                if let how { Text(how).font(.paper(15)).fixedSize(horizontal: false, vertical: true) }
            }
            Spacer(minLength: 4)
            action()
        }
        .padding(.bottom, 6)
        .overlay(alignment: .bottom) { Rectangle().fill(Color(uiColor: Theme.paperEdge)).frame(height: 1) }
    }
}
