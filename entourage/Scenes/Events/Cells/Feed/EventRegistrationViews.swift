//
//  EventRegistrationViews.swift
//  entourage
//
//  Zone « statut d'inscription » de l'écran détail d'un événement (EN-9897) :
//  bandeau « Vous êtes inscrit·e », toast « inscription annulée » et feuille de confirmation
//  de désinscription. Rendu SwiftUI, intégré à la cellule UIKit via un UIHostingController.
//

import SwiftUI
import UIKit

// MARK: - Accord en genre -

/// Libellés « inscrit·e » accordés au genre de l'utilisateur connecté : `female` → « inscrite »,
/// `male` → « inscrit », `secret` ou genre inconnu → « inscrit·e » (libellé de base).
enum RegistrationWording {
    enum Gender: Equatable {
        case female, male, neutral

        init(_ rawValue: String?) {
            switch rawValue {
            case "female": self = .female
            case "male": self = .male
            default: self = .neutral
            }
        }
    }

    /// Clé à utiliser : `<base>_female` / `<base>_male`, ou `<base>` pour le neutre.
    static func key(_ base: String, gender: String?) -> String {
        switch Gender(gender) {
        case .female: return base + "_female"
        case .male: return base + "_male"
        case .neutral: return base
        }
    }

    /// Texte localisé ; retombe sur le libellé de base si la variante n'existe pas dans la langue courante.
    static func text(_ base: String, gender: String? = UserDefaults.currentUser?.gender) -> String {
        let key = key(base, gender: gender)
        let text = key.localized
        return (text.isEmpty || text == key) ? base.localized : text
    }
}

// MARK: - Palette & polices (valeurs de la maquette Claude Design) -

private enum RegistrationStyle {
    static let bannerBackground = Color(red: 0xDE / 255, green: 0xF1 / 255, blue: 0xE8 / 255)  // #DEF1E8
    static let bannerBorder = Color(red: 0xC4 / 255, green: 0xE3 / 255, blue: 0xCF / 255)      // #C4E3CF
    static let checkGreen = Color(red: 0x20 / 255, green: 0x80 / 255, blue: 0x54 / 255)        // #208054
    static let ink = Color(red: 0x22 / 255, green: 0x22 / 255, blue: 0x22 / 255)                // #222222
    static let muted = Color(red: 0x6A / 255, green: 0x6A / 255, blue: 0x6A / 255)              // #6A6A6A
    static let handle = Color(red: 0xDD / 255, green: 0xDD / 255, blue: 0xDD / 255)             // #DDDDDD
    static let destructive = Color(red: 0xC4 / 255, green: 0x2B / 255, blue: 0x30 / 255)        // #C42B30
    static let orange = Color(UIColor.appOrange)                                                // #FF9739

    static func quicksandBold(_ size: CGFloat) -> UIFont { ApplicationTheme.getFontQuickSandBold(size: size) }
}

private extension View {
    /// Reproduit un `line-height` CSS : interligne + demi-interligne au-dessus et en dessous,
    /// de sorte que la hauteur du bloc vaille `n × lineHeight`.
    func registrationLineHeight(_ lineHeight: CGFloat, font: UIFont) -> some View {
        let extra = max(lineHeight - font.lineHeight, 0)
        return self
            .lineSpacing(extra)
            .padding(.vertical, extra / 2)
    }
}

// MARK: - Coche -

/// Trait de coche (pleine largeur du cadre, `box` = taille de la boîte de la maquette).
private struct RegistrationCheckShape: Shape {
    let points: [CGPoint]

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: first)
        for point in points.dropFirst() {
            path.addLine(to: point)
        }
        return path
    }
}

// MARK: - Bandeau « Vous êtes inscrit·e » -

private struct RegisteredBannerView: View {
    let onTap: () -> Void

    private var title: String { RegistrationWording.text("event_detail_registered_banner_title") }
    private var action: String { "event_detail_registered_banner_action".localized }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 0) {
                HStack(spacing: 10) {
                    ZStack {
                        Circle().fill(RegistrationStyle.checkGreen)
                        // Boîte 11x8 : M1 4 L4.2 7 L10 1, trait 1.8, extrémités arrondies.
                        RegistrationCheckShape(points: [CGPoint(x: 1, y: 4), CGPoint(x: 4.2, y: 7), CGPoint(x: 10, y: 1)])
                            .stroke(Color.white, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
                            .frame(width: 11, height: 8)
                    }
                    .frame(width: 24, height: 24)

                    Text(title)
                        .font(Font(RegistrationStyle.quicksandBold(15)))
                        .foregroundColor(RegistrationStyle.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)
                }

                Spacer(minLength: 12)

                Text(action)
                    .font(Font(ApplicationTheme.getFontNunitoSemiBold(size: 14)))
                    .foregroundColor(RegistrationStyle.orange)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .layoutPriority(1)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 13)
            .frame(maxWidth: .infinity)
            .background(RegistrationStyle.bannerBackground)
            .overlay(Rectangle().fill(RegistrationStyle.bannerBorder).frame(height: 1), alignment: .top)
            .overlay(Rectangle().fill(RegistrationStyle.bannerBorder).frame(height: 1), alignment: .bottom)
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
        // Un seul bouton pour VoiceOver.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(title) — \(action)"))
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Toast « inscription annulée » -

private struct UnregisteredToastView: View {
    let onClose: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle().fill(Color.white.opacity(0.15))
                // Boîte 10x8 : M1 4 L3.7 6.5 L9 1, trait 1.6, extrémités arrondies.
                RegistrationCheckShape(points: [CGPoint(x: 1, y: 4), CGPoint(x: 3.7, y: 6.5), CGPoint(x: 9, y: 1)])
                    .stroke(Color.white, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
                    .frame(width: 10, height: 8)
            }
            .frame(width: 20, height: 20)
            .accessibility(hidden: true)

            Text("event_unregister_success_toast".localized)
                .font(Font(ApplicationTheme.getFontNunitoSemiBold(size: 14)))
                .foregroundColor(.white)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            Button(action: onClose) {
                Text("×")
                    .font(.system(size: 18))
                    .foregroundColor(Color.white.opacity(0.6))
                    .frame(height: 20)
                    // Zone de toucher élargie sans changer la hauteur du toast.
                    .padding(10)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PlainButtonStyle())
            .padding(-10)
            .accessibilityLabel(Text("a11y_close".localized))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .frame(maxWidth: .infinity)
        .background(RegistrationStyle.ink)
    }
}

// MARK: - Zone de statut (bandeau ou toast) -

enum EventRegistrationStatus: Equatable {
    case hidden
    case registered
    case cancelled
}

struct EventRegistrationStatusView: View {
    let status: EventRegistrationStatus
    let onUnregister: () -> Void
    let onDismissToast: () -> Void

    var body: some View {
        switch status {
        case .hidden:
            EmptyView()
        case .registered:
            RegisteredBannerView(onTap: onUnregister)
        case .cancelled:
            UnregisteredToastView(onClose: onDismissToast)
        }
    }
}

// MARK: - Feuille de confirmation de désinscription -

private struct RoundedTopCorners: Shape {
    let radius: CGFloat

    func path(in rect: CGRect) -> Path {
        Path(UIBezierPath(roundedRect: rect,
                          byRoundingCorners: [.topLeft, .topRight],
                          cornerRadii: CGSize(width: radius, height: radius)).cgPath)
    }
}

struct EventUnregisterSheetView: View {
    /// Appelé une fois l'animation de fermeture terminée ; `true` si l'utilisateur a confirmé.
    let onFinish: (_ confirmed: Bool) -> Void

    @State private var isShown = false
    @State private var isClosing = false

    private let totalBottomPadding: CGFloat = 44

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .bottom) {
                Color.black.opacity(isShown ? 0.52 : 0)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture { close(confirmed: false) }
                    .accessibility(hidden: true)

                if isShown {
                    sheet(safeAreaBottom: proxy.safeAreaInsets.bottom)
                        .transition(.move(edge: .bottom))
                        .zIndex(1)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.28)) { isShown = true }
        }
    }

    private func sheet(safeAreaBottom: CGFloat) -> some View {
        VStack(spacing: 0) {
            RoundedRectangle(cornerRadius: 2)
                .fill(RegistrationStyle.handle)
                .frame(width: 36, height: 4)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, 12)
                .padding(.bottom, 20)
                .accessibility(hidden: true)

            Text("event_unregister_modal_title".localized)
                .font(Font(RegistrationStyle.quicksandBold(24)))
                .foregroundColor(RegistrationStyle.ink)
                .registrationLineHeight(30, font: RegistrationStyle.quicksandBold(24))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, 10)
                .accessibilityAddTraits(.isHeader)

            Text("event_unregister_modal_body".localized)
                .font(Font(ApplicationTheme.getFontNunitoRegular(size: 15)))
                .foregroundColor(RegistrationStyle.muted)
                .registrationLineHeight(22, font: ApplicationTheme.getFontNunitoRegular(size: 15))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, 28)

            VStack(spacing: 12) {
                Button(action: { close(confirmed: true) }) {
                    Text("event_unregister_modal_confirm".localized)
                        .font(Font(RegistrationStyle.quicksandBold(14)))
                        .kerning(0.2)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(Capsule().fill(RegistrationStyle.destructive))
                        .contentShape(Capsule())
                }
                .buttonStyle(PlainButtonStyle())

                Button(action: { close(confirmed: false) }) {
                    Text(RegistrationWording.text("event_unregister_modal_stay"))
                        .font(Font(RegistrationStyle.quicksandBold(14)))
                        .kerning(0.2)
                        .foregroundColor(RegistrationStyle.orange)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(Capsule().fill(Color.white))
                        .overlay(Capsule().strokeBorder(RegistrationStyle.handle, lineWidth: 1.5))
                        .contentShape(Capsule())
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
        .padding(.horizontal, 20)
        // 44 pt au total sous les boutons, zone de sécurité comprise (le fond de la feuille la recouvre).
        .padding(.bottom, max(totalBottomPadding - safeAreaBottom, 0))
        .frame(maxWidth: .infinity)
        .background(
            RoundedTopCorners(radius: 32)
                .fill(Color.white)
                .ignoresSafeArea(edges: .bottom)
        )
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { close(confirmed: false) }
    }

    private func close(confirmed: Bool) {
        guard !isClosing else { return }
        isClosing = true
        withAnimation(.easeIn(duration: 0.2)) { isShown = false }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
            onFinish(confirmed)
        }
    }
}

// MARK: - Présentation -

enum EventUnregisterSheet {
    /// Présente la feuille de confirmation par-dessus l'écran (fond assombri, feuille ancrée en bas).
    /// `onConfirm` est appelé après la fermeture de la feuille ; « Rester inscrit·e » ferme simplement.
    static func present(from viewController: UIViewController, onConfirm: @escaping () -> Void) {
        let host = UIHostingController(rootView: EventUnregisterSheetView(onFinish: { _ in }))
        host.rootView = EventUnregisterSheetView(onFinish: { [weak host] confirmed in
            host?.dismiss(animated: false) {
                if confirmed { onConfirm() }
            }
        })
        host.view.backgroundColor = .clear
        host.modalPresentationStyle = .overFullScreen
        viewController.present(host, animated: false)
    }
}
