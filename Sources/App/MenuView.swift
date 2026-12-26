import SwiftUI

/// The paper sheet over the game: main menu, pause and result.
struct MenuView: View {
    @ObservedObject var model: GameModel
    @Environment(\.accessibilityReduceMotion) private var isCalm

    var body: some View {
        ZStack {
            sheets
        }
        .animation(isCalm ? nil : .easeOut(duration: 0.24), value: model.screen)
        .environment(\.pressSound) { model.play(.press) }
    }

    /// A sheet rises into view. It leaves at once, so it never covers the first moments of play.
    @ViewBuilder
    private var sheets: some View {
        if let screen = model.screen {
            ZStack {
                // The shop leaves the ninja in view.
                if screen != .shop { Color(uiColor: Theme.ink).opacity(0.5).ignoresSafeArea() }
                if screen == .shop {
                    ShopView(model: model)
                } else {
                    // Large text or a small screen can need more room than there is.
                    ViewThatFits(in: .vertical) {
                        sheet(screen)
                        ScrollView { sheet(screen) }
                    }
                    .padding(.vertical, 6)
                }
            }
            .foregroundStyle(Color(uiColor: Theme.ink))
            .accessibilityAddTraits(.isModal)
            .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 18)), removal: .identity))
        }
    }

    @ViewBuilder
    private func sheet(_ screen: GameModel.Screen) -> some View {
        Group {
            switch screen {
            case .menu: MainMenu(model: model).frame(maxWidth: 700)
            case .pause: PauseMenu(model: model).frame(maxWidth: 340)
            case .result:
                if let result = model.result { ResultMenu(model: model, result: result).frame(maxWidth: 520) }
            case .revive: ReviveMenu(model: model).frame(maxWidth: 360)
            case .remind: ReminderMenu(model: model).frame(maxWidth: 420)
            case .shop: EmptyView()
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 14)
        .background {
            TornPaper().fill(Color(uiColor: Theme.torn)).shadow(color: Color(uiColor: Theme.shadow).opacity(0.4), radius: 1, y: 6)
        }
        .padding(.horizontal, 12)
    }
}

private struct MainMenu: View {
    @ObservedObject var model: GameModel

    var body: some View {
        VStack(spacing: 8) {
            Text(L10n.title).font(.paper(40, isBold: true)).accessibilityAddTraits(.isHeader)
            Text(model.giftTaken > 0 ? L10n.giftTaken(model.giftTaken) : L10n.goal).font(.paper(19))
            HStack(spacing: 10) {
                Button { model.pressMain() } label: {
                    Text("\(isFresh ? L10n.play : L10n.resumeGame): \(L10n.stageName(model.currentStage.stage?.number ?? 1))")
                }
                .buttonStyle(PaperButton(isMain: true))
                Button { model.open(.rift) } label: {
                    Text(model.progress.rift.map { "\(L10n.rift) · \(L10n.riftBest($0.distance))" } ?? L10n.rift)
                }
                .buttonStyle(PaperButton(color: StageTone.all[0].face))
                Button { model.openShop() } label: { Text("\(L10n.shop) · \(L10n.gems(model.wallet.gems))") }
                    .buttonStyle(PaperButton())
            }
            HStack(spacing: 8) {
                ForEach(LevelLayout.stages.compactMap(\.stage), id: \.number) { stage in
                    StageButton(number: stage.number, best: model.progress.best[stage.number]) {
                        model.open(LevelLayout.stages[stage.number - 1])
                    }
                    .disabled(!model.progress.isOpen(stage.number))
                }
            }
            HStack(spacing: 10) {
                Text(L10n.practice).font(.paper(19))
                Button(L10n.practiceChain) { model.open(.chainTest) }
                Button(L10n.practiceCombat) { model.open(.combatTest) }
                Button(L10n.practiceOni) { model.open(.oniStage) }
                Button { model.switchSound() } label: {
                    Image(systemName: model.isSoundOn ? "speaker.wave.2.fill" : "speaker.slash.fill")
                }
                .accessibilityLabel(L10n.sound(model.isSoundOn))
                Button { model.switchReminders() } label: {
                    Image(systemName: model.notifications.isOn ? "bell.fill" : "bell.slash.fill")
                }
                .accessibilityLabel(L10n.reminders(model.notifications.isOn))
            }
            .buttonStyle(PaperButton())
        }
        .overlay(alignment: .topTrailing) {
            if model.hasGift {
                Button(L10n.gift(GemReward.daily)) { model.takeGift() }.buttonStyle(PaperButton(color: Theme.gem))
            }
        }
    }

    private var isFresh: Bool { model.progress.best.isEmpty }
}

private struct StageButton: View {
    let number: Int
    let best: StageBest?
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            VStack(spacing: 0) {
                Text(L10n.stage(number)).font(.paper(15))
                Text(L10n.stageName(number)).font(.paper(19, isBold: true))
                    .lineLimit(2).minimumScaleFactor(0.7).multilineTextAlignment(.center)
                if isEnabled { Stars(count: best?.stars ?? 0, size: 17) } else { Text(L10n.locked).font(.paper(15)) }
                if let best { Text(L10n.best(best.score)).font(.paper(15)) }
            }
            .frame(maxWidth: .infinity, minHeight: 78)
        }
        .buttonStyle(PaperButton())
        .accessibilityElement(children: .combine)
    }
}

private struct PauseMenu: View {
    @ObservedObject var model: GameModel

    var body: some View {
        VStack(spacing: 8) {
            Text(L10n.paused).font(.paper(34, isBold: true)).accessibilityAddTraits(.isHeader)
            Button { model.resume() } label: { Text(L10n.resume).frame(maxWidth: .infinity) }
                .buttonStyle(PaperButton(isMain: true))
            Button { model.restart() } label: { Text(L10n.restart).frame(maxWidth: .infinity) }
            Button { model.showMenu() } label: { Text(L10n.menu).frame(maxWidth: .infinity) }
            Button { model.switchSound() } label: { Text(L10n.sound(model.isSoundOn)).frame(maxWidth: .infinity) }
        }
        .buttonStyle(PaperButton())
    }
}

/// Out of hearts: a video, or back to the lantern as always.
private struct ReviveMenu: View {
    let model: GameModel

    var body: some View {
        VStack(spacing: 8) {
            Text(L10n.reviveTitle).font(.paper(34, isBold: true)).accessibilityAddTraits(.isHeader)
            Text(L10n.reviveHow).font(.paper(19))
            Button { model.watchToRevive() } label: { Text(L10n.reviveYes).frame(maxWidth: .infinity) }
                .buttonStyle(PaperButton(isMain: true))
            Button { model.answerRevive(false) } label: { Text(model.level.isEndless ? L10n.endRun : L10n.reviveNo).frame(maxWidth: .infinity) }
                .buttonStyle(PaperButton())
        }
    }
}

/// Before iOS asks: what the reminders are, and an easy way past them. Or, after a refusal, the way to the settings of iOS.
private struct ReminderMenu: View {
    @ObservedObject var model: GameModel

    var body: some View {
        let isBlocked = model.notifications.access == .refused
        VStack(spacing: 8) {
            Text(isBlocked ? L10n.remindBlocked : L10n.remindTitle).font(.paper(32, isBold: true)).accessibilityAddTraits(.isHeader)
            Text(isBlocked ? L10n.remindBlockedHow : L10n.remindHow).font(.paper(19)).multilineTextAlignment(.center)
            Button { model.answerReminders(true) } label: {
                Text(isBlocked ? L10n.remindSettings : L10n.remindYes).frame(maxWidth: .infinity)
            }
            .buttonStyle(PaperButton(isMain: true))
            Button { model.answerReminders(false) } label: { Text(L10n.remindNo).frame(maxWidth: .infinity) }
                .buttonStyle(PaperButton())
        }
    }
}

private struct ResultMenu: View {
    @ObservedObject var model: GameModel
    let result: GameModel.Result

    var body: some View {
        VStack(spacing: 5) {
            Text(result.rift == nil ? L10n.done : L10n.riftOver).font(.paper(32, isBold: true)).accessibilityAddTraits(.isHeader)
            if result.stage != nil { Stars(count: result.stars, size: 28) }
            if let rift = result.rift {
                VStack(spacing: 2) {
                    row(L10n.rowDistance, rift.distance, size: 24)
                    row(L10n.rowKills, rift.kills)
                    row(L10n.rowScore, rift.score)
                }
                .frame(maxWidth: 300)
            }
            HStack(spacing: 14) {
                if result.rift == nil { Text(L10n.cuts(result.cuts, of: result.enemies, seconds: result.time)) }
                if result.isNewBest { Text(L10n.newBest).foregroundStyle(Color(uiColor: Theme.deepRed)) }
            }
            .font(.paper(18))
            if result.stage != nil { scores }
            if isLast { Text(L10n.allDone).font(.paper(18)) }
            if result.gems > 0 { gems }
            HStack(spacing: 8) {
                if model.nextStage != nil {
                    Button { model.pressMain() } label: { Text(L10n.next).frame(maxWidth: .infinity) }
                        .buttonStyle(PaperButton(isMain: true))
                }
                Button { model.restart() } label: { Text(L10n.again).frame(maxWidth: .infinity) }
                    .buttonStyle(PaperButton(isMain: model.nextStage == nil))
                Button { model.leaveResult() } label: { Text(L10n.menu).frame(maxWidth: .infinity) }
                    .buttonStyle(PaperButton())
            }
            .padding(.top, 4)
        }
    }

    private var gems: some View {
        HStack(spacing: 12) {
            Text(L10n.gemsEarned(result.isDoubled ? result.gems * 2 : result.gems))
                .font(.paper(20, isBold: true)).foregroundStyle(Color(uiColor: Theme.gem))
            if result.isDoubled {
                Text(L10n.gemsDoubled).font(.paper(18))
            } else if model.ads.isVideoReady {
                Button { model.doubleGems() } label: { Text(L10n.gemsDouble) }.buttonStyle(PaperButton())
            }
        }
    }

    private var isLast: Bool { result.stage?.number == LevelLayout.stages.count }

    private var scores: some View {
        VStack(spacing: 2) {
            HStack(spacing: 28) {
                row(L10n.rowPoints, result.points)
                row(L10n.rowTime, result.timeBonus)
            }
            HStack(spacing: 28) {
                row(L10n.rowUnhurt, result.unhurtBonus)
                row(L10n.rowFalls, -result.fallCost)
            }
            Rectangle().frame(height: 2)
            row(L10n.rowScore, result.score, size: 24)
        }
    }

    private func row(_ name: String, _ value: Int, size: CGFloat = 18) -> some View {
        HStack {
            Text(name)
            Spacer()
            Text(value, format: .number.grouping(.never)).monospacedDigit()
        }
        .font(.paper(size, isBold: size > 20))
        .accessibilityElement(children: .combine)
    }
}

private struct Stars: View {
    let count: Int
    let size: CGFloat

    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<3, id: \.self) { index in
                Image(systemName: "star.fill").foregroundStyle(Color(uiColor: index < count ? Theme.red : Theme.paperEdge))
            }
        }
        .font(.system(size: size))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.stars(count))
    }
}

struct PaperButton: ButtonStyle {
    var isMain = false
    /// Other colors than the usual ones, for prices and the open tab.
    var color: UIColor?
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.pressSound) private var pressSound

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.paper(isMain ? 22 : 18, isBold: isMain))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .foregroundStyle(Color(uiColor: isMain || color != nil ? Theme.torn : Theme.ink))
            .padding(.horizontal, isMain ? 18 : 10)
            .frame(minHeight: 44)
            .background(Color(uiColor: color ?? (isMain ? Theme.red : Theme.top)), in: RoundedRectangle(cornerRadius: 4))
            .overlay { RoundedRectangle(cornerRadius: 4).stroke(Color(uiColor: Theme.ink), lineWidth: 2) }
            .brightness(configuration.isPressed ? -0.08 : 0)
            .opacity(isEnabled ? 1 : 0.45)
            .contentShape(Rectangle())
            .onChange(of: configuration.isPressed) { _, isPressed in
                if isPressed { pressSound() }
            }
    }
}

private struct PressSoundKey: EnvironmentKey {
    static let defaultValue: () -> Void = {}
}

private extension EnvironmentValues {
    /// What every button plays.
    var pressSound: () -> Void {
        get { self[PressSoundKey.self] }
        set { self[PressSoundKey.self] = newValue }
    }
}

/// A sheet with slightly uneven edges, always the same ones.
struct TornPaper: Shape {
    func path(in rect: CGRect) -> Path {
        var random = PaperRandom(seed: 31)
        func side(from start: CGPoint, to end: CGPoint) -> [CGPoint] {
            let isLevel = abs(end.x - start.x) > abs(end.y - start.y)
            return (0..<12).map { step in
                let share = CGFloat(step) / 12, dent = random.next() * 3
                let x = start.x + (end.x - start.x) * share, y = start.y + (end.y - start.y) * share
                return isLevel ? CGPoint(x: x, y: y + (y < rect.midY ? dent : -dent)) : CGPoint(x: x + (x < rect.midX ? dent : -dent), y: y)
            }
        }
        let corners = [
            CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY),
            CGPoint(x: rect.maxX, y: rect.maxY), CGPoint(x: rect.minX, y: rect.maxY)
        ]
        var path = Path()
        path.addLines(corners.indices.flatMap { side(from: corners[$0], to: corners[($0 + 1) % 4]) })
        path.closeSubpath()
        return path
    }
}

extension Font {
    static func paper(_ size: CGFloat, isBold: Bool = false) -> Font {
        .custom(isBold ? Theme.boldFont : Theme.font, size: size)
    }
}
