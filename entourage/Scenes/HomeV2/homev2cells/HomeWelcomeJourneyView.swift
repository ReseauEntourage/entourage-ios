import Foundation
import SwiftUI
import Combine

enum WelcomeJourneyStepType: Equatable, CaseIterable {
    case video
    case nationalGroups
    case webinar
    case papotages

    /// Events renvoyés par `home/summary` quand l'étape est réellement faite. L'étape « premier événement »
    /// accepte aussi `onboarding.outing.first_event` (inscription à n'importe quel événement hors webinaire).
    var completedEvents: [String] {
        switch self {
        case .papotages: return [completedEvent, "onboarding.outing.first_event"]
        default: return [completedEvent]
        }
    }

    /// Event historique de l'étape (sert aussi à fabriquer l'event `..._skipped`).
    var completedEvent: String {
        switch self {
        case .video: return "onboarding.resource.welcome_watched"
        case .nationalGroups: return "onboarding.neighborhood.national"
        case .webinar: return "onboarding.outing.webinar_or_first_steps"
        case .papotages: return "onboarding.outing.papotages"
        }
    }

    /// Event renvoyé par `home/summary` quand l'étape a été passée (`..._skipped`).
    var skippedEvent: String { completedEvent + "_skipped" }

    /// Valeur du paramètre `step` de `POST users/onboarding_step_skipped`.
    var skipApiStep: String {
        switch self {
        case .video: return "welcome_watched"
        case .nationalGroups: return "neighborhood_national"
        case .webinar: return "webinar_or_first_steps"
        case .papotages: return "papotages"
        }
    }

    /// Suffixe des accessibilityIdentifier (tests UI) : welcome_step_<id>, welcome_step_<id>_skip…
    var identifier: String {
        switch self {
        case .video: return "video"
        case .nationalGroups: return "national"
        case .webinar: return "webinar"
        case .papotages: return "papotages"
        }
    }
}

enum WelcomeJourneyStepState {
    case completed
    case skipped
    case active
}

struct WelcomeJourneyStep {
    let type: WelcomeJourneyStepType
    let title: String
    let subtitle: String
    let buttonTitle: String
    let iconName: String
    var state: WelcomeJourneyStepState = .active

    /// « Étape 1 » à « Étape 4 », affiché au-dessus du titre quel que soit l'état de l'étape.
    var numberText: String {
        let number = (WelcomeJourneyStepType.allCases.firstIndex(of: type) ?? 0) + 1
        return String(format: "home_v2_welcome_step_number".localized, number)
    }
}

class WelcomeJourneyViewModel: ObservableObject {
    @Published var steps: [WelcomeJourneyStep] = []
    /// Les 4 étapes sont franchies (et le parcours n'a pas été retiré pour une autre raison) : fenêtre de félicitations due.
    private(set) var shouldCelebrate: Bool = false
    @Published var hideEntirely: Bool = false

    var onStepTapped: ((WelcomeJourneyStepType) -> Void)?
    var onSkipTapped: ((WelcomeJourneyStepType) -> Void)?
    var onHideTapped: (() -> Void)?

    /// Les étapes ne sont plus verrouillées : chacune est "terminée", "passée" ou "à faire"
    /// indépendamment des autres.
    static func state(of type: WelcomeJourneyStepType, events: [String]) -> WelcomeJourneyStepState {
        if type.completedEvents.contains(where: events.contains) { return .completed }
        if events.contains(type.skippedEvent) { return .skipped }
        return .active
    }

    /// État d'une étape : `journey.steps` (porté par le backend) quand il connaît l'étape, sinon les events.
    static func state(of type: WelcomeJourneyStepType, events: [String], journey: OnboardingJourney?) -> WelcomeJourneyStepState {
        switch journey?.steps?[type.skipApiStep] {
        case "done": return .completed
        case "skipped": return .skipped
        case "todo": return .active
        default: return state(of: type, events: events)
        }
    }

    /// `journey` : `user.onboarding_journey` de `home/summary`. Quand il est présent, le backend décide du retrait
    /// du parcours (terminé, masqué, 14 jours d'inactivité, 30 jours) ; absent, on garde la logique locale.
    ///
    /// Un parcours dont les 4 étapes sont franchies (faites ou passées) disparaît de l'accueil, sans encart : c'est la
    /// fenêtre de félicitations (`shouldCelebrate`) qui prend le relais (EN-9945).
    func update(with userEvents: [String]?, groupCount: Int, journey: OnboardingJourney? = nil) {
        let events = userEvents ?? []

        let states = WelcomeJourneyStepType.allCases.map { Self.state(of: $0, events: events, journey: journey) }
        // Une étape passée compte comme une étape faite : le parcours est franchi quand plus rien n'est à faire.
        let allResolved = states.allSatisfy { $0 != .active }

        // Retrait décidé par le backend pour une autre raison que « terminé » (masqué, inactivité, plafond) : pas de fenêtre.
        let removedForAnotherReason = journey?.isRemoved == true && journey?.removedReason != "completed"
        shouldCelebrate = (allResolved || journey?.removedReason == "completed") && !removedForAnotherReason

        if journey?.isRemoved == true || allResolved {
            hideEntirely = true
            return
        }

        hideEntirely = false

        steps = [
            WelcomeJourneyStep(
                type: .video,
                title: "home_v2_welcome_video_title".localized,
                subtitle: "home_v2_welcome_video_subtitle".localized,
                buttonTitle: "home_v2_welcome_video_btn".localized,
                iconName: "video.fill",
                state: states[0]
            ),
            WelcomeJourneyStep(
                type: .nationalGroups,
                title: "home_v2_welcome_national_title".localized,
                subtitle: "home_v2_welcome_national_subtitle".localized,
                buttonTitle: "home_v2_welcome_national_btn".localized,
                iconName: "person.3.fill",
                state: states[1]
            ),
            WelcomeJourneyStep(
                type: .webinar,
                title: "home_v2_welcome_webinar_title".localized,
                subtitle: "home_v2_welcome_webinar_subtitle".localized,
                buttonTitle: "home_v2_welcome_webinar_btn".localized,
                iconName: "person.2.fill",
                state: states[2]
            ),
            WelcomeJourneyStep(
                type: .papotages,
                title: "home_v2_welcome_papotages_title".localized,
                subtitle: "home_v2_welcome_papotages_subtitle".localized,
                buttonTitle: "home_v2_welcome_papotages_btn".localized,
                iconName: "message.fill",
                state: states[3]
            )
        ]
    }
    var completedCount: Int {
        steps.filter { $0.state == .completed }.count
    }

    var skippedCount: Int {
        steps.filter { $0.state == .skipped }.count
    }

    /// Phrase lue par VoiceOver à la place du compteur : « 1 étape faite sur 4 » (pluriel dès 2).
    var progressText: String {
        let key = completedCount >= 2 ? "home_v2_welcome_progress_other" : "home_v2_welcome_progress_one"
        return String(format: key.localized, completedCount, max(steps.count, 1))
    }

    /// Prochaine étape à faire, dans l'ordre suggéré : c'est la seule avec le bouton plein.
    var nextStepType: WelcomeJourneyStepType? {
        steps.first(where: { $0.state == .active })?.type
    }

    /// Étapes encore à faire (ni faites, ni passées).
    var pendingStepTypes: [WelcomeJourneyStepType] {
        steps.filter { $0.state == .active }.map(\.type)
    }

    var microcopy: String {
        (completedCount == 0 ? "home_v2_welcome_microcopy_0" : "home_v2_welcome_microcopy_1").localized
    }
}

/// Polices du parcours : les polices maison, qui grandissent avec la taille de texte du système.
private enum WelcomeFont {
    static func quicksand(_ size: CGFloat, _ style: UIFont.TextStyle = .body) -> Font {
        Font(UIFontMetrics(forTextStyle: style).scaledFont(for: UIFont(name: "Quicksand-Bold", size: size) ?? .boldSystemFont(ofSize: size)))
    }
    static func nunito(_ size: CGFloat, bold: Bool = false, _ style: UIFont.TextStyle = .body) -> Font {
        let name = bold ? "NunitoSans-Bold" : "NunitoSans-Regular"
        return Font(UIFontMetrics(forTextStyle: style).scaledFont(for: UIFont(name: name, size: size) ?? .systemFont(ofSize: size)))
    }
}

/// Défilement horizontal qui s'accroche à une carte (iOS 17+) ; avant, simple défilement libre.
private struct WelcomeCarouselScroll<Content: View>: View {
    let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }

    var body: some View {
        if #available(iOS 17.0, *) {
            ScrollView(.horizontal, showsIndicators: false) {
                content.scrollTargetLayout()
            }
            .contentMargins(.horizontal, 16, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                content.padding(.horizontal, 16)
            }
        }
    }
}

struct HomeWelcomeJourneyView: View {
    @ObservedObject var viewModel: WelcomeJourneyViewModel
    @State private var showHideConfirmation = false
    @Environment(\.sizeCategory) private var sizeCategory

    /// Largeur d'une carte du carrousel (maquette EN-9938).
    static let cardWidth: CGFloat = 300

    var body: some View {
        if viewModel.hideEntirely {
            EmptyView()
        } else {
            // Espacements réduits pour compacter la vue
            VStack(alignment: .leading, spacing: 10) {
                // Header
                HStack(alignment: .center) {
                    Text("home_v2_welcome_title".localized)
                        .font(WelcomeFont.quicksand(18, .title3))
                        .accessibilityAddTraits(.isHeader)
                        .foregroundColor(.black)
                    Spacer()
                    Menu {
                        Button(action: { showHideConfirmation = true }) {
                            Text("home_v2_welcome_hide_menu".localized)
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(.black)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("home_v2_welcome_more".localized)
                    .accessibilityIdentifier("welcome_journey_more")
                }
                .padding(.horizontal, 16)

                // Progression : une barre par étape, remplie seulement quand l'étape est faite (jamais si passée),
                // et le compteur visible à droite (« 1 étape faite sur 4 ») qui compte les mêmes étapes.
                HStack(spacing: 10) {
                    HStack(spacing: 6) {
                        ForEach(viewModel.steps.indices, id: \.self) { index in
                            Capsule()
                                .fill(viewModel.steps[index].state == .completed ? Color("orange_app") : Color("orange_light_a50").opacity(0.5))
                                .frame(height: 6)
                        }
                    }
                    .accessibilityHidden(true)

                    Text(viewModel.progressText)
                        .font(WelcomeFont.nunito(12, bold: true, .caption1))
                        .foregroundColor(Color("orange_app"))
                        .lineLimit(2)
                        .multilineTextAlignment(.trailing)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("welcome_journey_progress")
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 4)

                // Microcopy
                Text(viewModel.microcopy)
                    .font(WelcomeFont.nunito(13, .footnote))
                    .foregroundColor(Color.gray)
                    .padding(.horizontal, 16)
                    // Rapproche le texte des cartes (le VStack parent met 10 pt entre ses éléments).
                    .padding(.bottom, -6)

                // Carrousel : une carte par étape, toutes accessibles dans l'ordre souhaité. Toutes les cartes ont la
                // même hauteur (celle de la plus haute, qui grandit avec la police), contenu aligné en haut.
                WelcomeCarouselScroll {
                    HStack(alignment: .top, spacing: 12) {
                        ForEach(viewModel.steps.indices, id: \.self) { index in
                            let step = viewModel.steps[index]
                            WelcomeJourneyStepView(
                                step: step,
                                isNextStep: step.type == viewModel.nextStepType,
                                onTap: { viewModel.onStepTapped?(step.type) },
                                onSkip: { viewModel.onSkipTapped?(step.type) }
                            )
                            .frame(width: Self.cardWidth)
                        }
                    }
                    // Toutes les cartes prennent la hauteur de la plus haute, quel que soit leur état.
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 2)
                }
                .padding(.bottom, 16)
                .accessibilityIdentifier("welcome_journey_carousel")
            }
            .padding(.top, 32)
            .background(Color("white_orange_home")) // matches the table view background
            .fixedSize(horizontal: false, vertical: true)
            .sheet(isPresented: $showHideConfirmation) {
                WelcomeJourneyHideSheet(
                    onConfirm: {
                        showHideConfirmation = false
                        viewModel.onHideTapped?()
                    },
                    onCancel: { showHideConfirmation = false }
                )
            }
        }
    }
}

/// Carte d'une étape du carrousel : icône, titre, état, sous-titre (2 lignes), puis le bouton d'action et « Passer » sur
/// une même ligne. Une étape terminée n'a aucun bouton ; une étape passée a seulement « Découvrir cette étape ».
struct WelcomeJourneyStepView: View {
    let step: WelcomeJourneyStep
    /// Seule la prochaine étape à faire a le bouton plein ; les autres ont un bouton en contour.
    var isNextStep: Bool = true
    let onTap: () -> Void
    let onSkip: () -> Void

    @Environment(\.sizeCategory) private var sizeCategory

    private var id: String { "welcome_step_\(step.type.identifier)" }
    private var isSkipped: Bool { step.state == .skipped }
    /// Police du système très agrandie (tailles d'accessibilité) : l'état passe sous le titre et rien n'est coupé.
    private var isLargeText: Bool { sizeCategory.isAccessibilityCategory }

    private var icon: some View {
        ZStack {
            Circle()
                .fill(iconBackground)
                .frame(width: 32, height: 32)

            Image(systemName: step.state == .completed ? "checkmark" : step.iconName)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(iconForeground)
                .accessibilityHidden(true)
        }
    }

    private var titleText: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(step.numberText)
                .font(WelcomeFont.nunito(11, bold: true, .caption2))
                .foregroundColor(Color.gray)
                .accessibilityIdentifier("\(id)_number")
            Text(step.title)
                .font(WelcomeFont.quicksand(14, .subheadline))
                .foregroundColor(titleColor)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 2)
    }

    /// Icône, titre et état : l'état à droite du titre, ou dessous quand la police du système est très agrandie.
    @ViewBuilder
    private var header: some View {
        if isLargeText {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .top, spacing: 10) {
                    icon
                    titleText
                }
                chip
            }
        } else {
            HStack(alignment: .top, spacing: 10) {
                icon
                titleText
                Spacer(minLength: 4)
                chip
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 6) {
                header

                Text(step.subtitle)
                    .font(WelcomeFont.nunito(12.5, .footnote))
                    .foregroundColor(step.state == .completed ? Color("green_middle") : Color.gray)
                    .multilineTextAlignment(.leading)
                    // 2 lignes au plus ; avec une police agrandie la carte grandit plutôt que de couper le texte.
                    .lineLimit(isLargeText ? nil : 2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .contentShape(Rectangle())
            .onTapGesture {
                if step.state != .completed { onTap() }
            }

            if isSkipped {
                Button(action: onTap) {
                    Text("home_v2_welcome_redo".localized)
                        .font(WelcomeFont.quicksand(13, .footnote))
                        .foregroundColor(Color("orange_app"))
                        .underline()
                        .frame(minHeight: 40, alignment: .leading)
                }
                .buttonStyle(PlainButtonStyle())
                .accessibilityIdentifier("\(id)_redo")
            }

            // Bouton d'action + « Passer » sur la même ligne (uniquement si l'étape est à faire)
            if step.state == .active {
                HStack(spacing: 8) {
                    Button(action: onTap) {
                        Text(step.buttonTitle)
                            .font(WelcomeFont.quicksand(13, .subheadline))
                            .foregroundColor(isNextStep ? .white : Color("orange_app"))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.vertical, 10)
                            .padding(.horizontal, 8)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(isNextStep ? Color("orange_app") : Color.white)
                            .cornerRadius(32)
                            .overlay(
                                RoundedRectangle(cornerRadius: 32)
                                    .stroke(Color("orange_app"), lineWidth: isNextStep ? 0 : 2)
                            )
                    }
                    .buttonStyle(PlainButtonStyle())
                    .accessibilityIdentifier("\(id)_cta")

                    Button(action: onSkip) {
                        Text("home_v2_welcome_skip".localized)
                            .font(WelcomeFont.quicksand(13, .footnote))
                            .foregroundColor(Color.gray)
                            .underline()
                            .padding(.horizontal, 6)
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .buttonStyle(PlainButtonStyle())
                    .accessibilityIdentifier("\(id)_skip")
                }
            }
        }
        // La carte s'étire à la hauteur imposée par le carrousel : même hauteur pour « Terminé », « Passée » et « À faire ».
        .frame(maxHeight: .infinity, alignment: .top)
        .padding(12)
        .background(cardBackground)
        .cornerRadius(14)
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(borderColor, style: StrokeStyle(lineWidth: step.state == .active ? 2 : 1, dash: isSkipped ? [5, 4] : []))
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(id)
        .accessibilityValue(stateValue)
    }

    // MARK: - Style

    /// Valeur exposée à VoiceOver et aux tests UI : done / skipped / todo.
    private var stateValue: String {
        switch step.state {
        case .completed: return "done"
        case .skipped: return "skipped"
        case .active: return "todo"
        }
    }

    private var iconBackground: Color {
        switch step.state {
        case .completed: return Color("green_middle")
        case .skipped: return Color(red: 0.925, green: 0.906, blue: 0.894)
        case .active: return Color("orange_light_a50").opacity(0.3)
        }
    }

    private var iconForeground: Color {
        switch step.state {
        case .completed: return .white
        case .skipped: return Color.gray
        case .active: return Color("orange_app")
        }
    }

    private var titleColor: Color {
        switch step.state {
        case .completed: return Color("green_middle")
        case .skipped: return Color.gray
        case .active: return Color.black
        }
    }

    /// Terminée : fond vert clair (#DEF1E8) ; passée : gris clair ; à faire : blanc.
    private var cardBackground: Color {
        switch step.state {
        case .completed: return Color("green_light")
        case .skipped: return Color(red: 0.969, green: 0.957, blue: 0.949)
        case .active: return Color.white
        }
    }

    private var borderColor: Color {
        switch step.state {
        case .active: return Color("orange_app")
        case .completed: return Color("green_middle")
        case .skipped: return Color(red: 0.812, green: 0.792, blue: 0.792)
        }
    }

    @ViewBuilder
    private var chip: some View {
        switch step.state {
        case .completed:
            Text("home_v2_welcome_done".localized)
                .font(WelcomeFont.nunito(12, bold: true, .caption1))
                .foregroundColor(Color("green_middle"))
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.white.opacity(0.6))
                .cornerRadius(12)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color("green_middle"), lineWidth: 1)
                )
        case .skipped:
            Text("home_v2_welcome_skipped".localized)
                .font(WelcomeFont.nunito(12, bold: true, .caption1))
                .foregroundColor(Color(red: 0.373, green: 0.353, blue: 0.341))
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color(red: 0.925, green: 0.906, blue: 0.894))
                .cornerRadius(12)
        case .active:
            Text("home_v2_welcome_todo".localized)
                .font(WelcomeFont.nunito(12, bold: true, .caption1))
                .foregroundColor(Color("orange_app"))
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color("orange_light_a50").opacity(0.3))
                .cornerRadius(12)
        }
    }
}

/// Bottom sheet de confirmation avant de masquer le parcours de bienvenue.
struct WelcomeJourneyHideSheet: View {
    let onConfirm: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Text("home_v2_welcome_hide_title".localized)
                .font(.custom("Quicksand-Bold", size: 18))
                .accessibilityAddTraits(.isHeader)
                .foregroundColor(.black)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 28)

            Text("home_v2_welcome_hide_message".localized)
                .font(.custom("NunitoSans-Regular", size: 14))
                .foregroundColor(Color.gray)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Button(action: onConfirm) {
                Text("home_v2_welcome_hide_confirm".localized)
                    .font(.custom("Quicksand-Bold", size: 14))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(Color("orange_app"))
                    .cornerRadius(32)
            }
            .buttonStyle(PlainButtonStyle())
            .accessibilityIdentifier("welcome_journey_hide_confirm")

            Button(action: onCancel) {
                Text("home_v2_welcome_hide_cancel".localized)
                    .font(.custom("Quicksand-Bold", size: 14))
                    .foregroundColor(Color("orange_app"))
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(Color.white)
                    .cornerRadius(32)
                    .overlay(RoundedRectangle(cornerRadius: 32).stroke(Color("orange_app"), lineWidth: 2))
            }
            .buttonStyle(PlainButtonStyle())
            .accessibilityIdentifier("welcome_journey_hide_cancel")

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 16)
        .background(Color.white.edgesIgnoringSafeArea(.all))
        .modifier(WelcomeJourneyHideSheetDetents())
    }
}

/// Hauteur de la bottom sheet (iOS 16+) ; sur iOS 14-15 la sheet reste pleine hauteur.
private struct WelcomeJourneyHideSheetDetents: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 16.0, *) {
            content.presentationDetents([.height(340)])
        } else {
            content
        }
    }
}
