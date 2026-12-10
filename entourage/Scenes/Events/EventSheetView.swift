//
//  EventSheetView.swift
//  entourage
//
//  Page d'une fiche « Bon à savoir » (change improve-event-journey, écrans `V2-Fiche-*` de la maquette) :
//  barre avec retour rond et titre, bandeau d'illustration, kicker, titre, blocs de contenu et bouton
//  « Retour à l'événement ». Le contenu vient de EventSheetContentCatalog.
//

import SwiftUI
import UIKit

struct EventSheetView: View {
    let sheet: EventSheet
    let content: EventSheetContent
    let close: () -> Void

    private let pageBackground = Color(eventHex: "#FFFCFA")
    private let tileBackground = Color(eventHex: "#FEEAE3")
    private let lineColor = Color(eventHex: "#EBEBEB")

    var body: some View {
        VStack(spacing: 0) {
            navigationBar
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    hero
                    header
                    ForEach(Array(content.blocks.enumerated()), id: \.offset) { _, block in
                        blockView(block)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 24)
            }
            footer
        }
        .background(pageBackground.edgesIgnoringSafeArea(.all))
    }

    // MARK: Barre

    private var navigationBar: some View {
        HStack {
            Button(action: close) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(EventDetailStyle.ink)
                    .frame(width: 33, height: 33)
                    .background(Circle().fill(Color.white))
                    .overlay(Circle().stroke(EventDetailStyle.roundButtonBorder, lineWidth: 1))
            }
            .accessibility(label: Text("a11y_back".localized))
            .accessibility(identifier: "event_sheet_back")
            Spacer()
            Text(sheet.title)
                .font(EventDetailStyle.quicksandBold(15))
                .foregroundColor(EventDetailStyle.ink)
                .lineLimit(1)
                .accessibility(addTraits: .isHeader)
            Spacer()
            Color.clear.frame(width: 33, height: 33)
        }
        .padding(.horizontal, 20)
        .frame(height: 56)
        .overlay(Rectangle().fill(lineColor).frame(height: 1), alignment: .bottom)
    }

    // MARK: Illustration

    private var hero: some View {
        let symbols = content.heroSymbols
        return ZStack(alignment: .topLeading) {
            Color(eventHex: "#FFEADC")
            disc(symbols[0], size: 56, background: "#FF9739", foreground: "#FFFFFF", angle: -8)
                .offset(x: 34, y: 26)
            disc(symbols[1], size: 64, background: "#FFC849", foreground: "#5C4632", angle: 0)
                .offset(x: 150, y: 54)
            disc(symbols[2], size: 52, background: "#C0E9EA", foreground: "#0F355B", angle: 10)
                .offset(x: 252, y: 18)
            Circle().fill(EventDetailStyle.orangeDark).frame(width: 10, height: 10)
                .offset(x: 290, y: 100)
            RoundedRectangle(cornerRadius: 4).fill(EventDetailStyle.orange).frame(width: 7, height: 16)
                .rotationEffect(.degrees(30))
                .offset(x: 118, y: 22)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .frame(height: 132)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .accessibility(hidden: true)
    }

    private func disc(_ symbol: String, size: CGFloat, background: String, foreground: String, angle: Double) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 20, weight: .semibold))
            .foregroundColor(Color(eventHex: foreground))
            .frame(width: size, height: size)
            .background(Circle().fill(Color(eventHex: background)))
            .rotationEffect(.degrees(angle))
    }

    // MARK: En-tête

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "book")
                    .font(.system(size: 13, weight: .semibold))
                Text(String(format: "event_sheet_kicker".localized, sheet.readMinutes))
                    .font(EventDetailStyle.nunitoBold(12))
            }
            .foregroundColor(EventDetailStyle.orange)
            Text(content.title)
                .font(EventDetailStyle.quicksandBold(24))
                .foregroundColor(EventDetailStyle.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibility(addTraits: .isHeader)
                .accessibility(identifier: "event_sheet_\(sheet.id)")
            if let subtitle = content.subtitle {
                Text(subtitle)
                    .font(EventDetailStyle.nunito(15))
                    .foregroundColor(EventDetailStyle.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: Blocs

    @ViewBuilder
    private func blockView(_ block: EventSheetBlock) -> some View {
        switch block {
        case .questions(let questions):
            VStack(alignment: .leading, spacing: 6) {
                ForEach(questions, id: \.self) { question in
                    Text(question)
                        .font(EventDetailStyle.quicksandBold(16))
                        .foregroundColor(EventDetailStyle.orangeDark)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.vertical, 4)
            .padding(.leading, 14)
            .overlay(Rectangle().fill(EventDetailStyle.orange).frame(width: 3), alignment: .leading)
        case .paragraph(let text):
            Text(text)
                .font(EventDetailStyle.nunito(13))
                .foregroundColor(EventDetailStyle.ink)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        case .section(let symbol, let title, let text):
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: symbol)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(EventDetailStyle.orange)
                    .frame(width: 40, height: 40)
                    .background(RoundedRectangle(cornerRadius: 12).fill(tileBackground))
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(EventDetailStyle.quicksandBold(15))
                        .foregroundColor(EventDetailStyle.ink)
                        .accessibility(addTraits: .isHeader)
                    Text(text)
                        .font(EventDetailStyle.nunito(13))
                        .foregroundColor(EventDetailStyle.ink)
                        .lineSpacing(3)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        case .banner(let bold, let text):
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "heart")
                    .font(.system(size: 18, weight: .semibold))
                    .padding(.top, 1)
                (Text(bold).font(EventDetailStyle.nunitoBold(15)) + Text(text).font(EventDetailStyle.nunito(15)))
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundColor(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16).fill(EventDetailStyle.orange))
        case .tips(let title, let items):
            VStack(alignment: .leading, spacing: 10) {
                Text(title)
                    .font(EventDetailStyle.quicksandBold(15))
                    .foregroundColor(EventDetailStyle.ink)
                    .accessibility(addTraits: .isHeader)
                ForEach(items, id: \.bold) { item in
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(EventDetailStyle.orange)
                            .padding(.top, 3)
                        (Text(item.bold).font(EventDetailStyle.nunitoBold(13)) + Text(item.text).font(EventDetailStyle.nunito(13)))
                            .foregroundColor(EventDetailStyle.ink)
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16).fill(Color.white))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(EventDetailStyle.roundButtonBorder, lineWidth: 1))
        case .highlight(let title, let text):
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "heart")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(EventDetailStyle.orange)
                    Text(title)
                        .font(EventDetailStyle.quicksandBold(15))
                        .foregroundColor(EventDetailStyle.ink)
                        .accessibility(addTraits: .isHeader)
                }
                Text(text)
                    .font(EventDetailStyle.nunito(13))
                    .foregroundColor(EventDetailStyle.ink)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16).fill(EventDetailStyle.softBackground))
        }
    }

    // MARK: Pied

    private var footer: some View {
        Button(action: close) {
            Text("event_sheet_back_to_event".localized)
                .font(EventDetailStyle.quicksandBold(14))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(Capsule().fill(EventDetailStyle.orange))
        }
        .accessibility(identifier: "event_sheet_back_to_event")
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 12)
        .background(pageBackground)
    }
}

// MARK: - Présentation -

/// Ouvre une fiche en plein écran, depuis la page d'un événement ou par lien profond, et journalise la vue.
enum EventSheetPresenter {

    /// - Returns: faux si l'identifiant ne correspond à aucune fiche livrée (le lien est alors ignoré).
    @discardableResult
    static func present(sheetId: String, from presenter: UIViewController?) -> Bool {
        guard let sheet = EventSheetCatalog.sheet(withId: sheetId),
              let content = EventSheetContentCatalog.content(forSheetId: sheetId),
              let presenter = presenter else { return false }

        weak var hostRef: UIViewController?
        let host = UIHostingController(rootView: EventSheetView(sheet: sheet, content: content, close: {
            hostRef?.dismiss(animated: true)
        }))
        hostRef = host
        host.modalPresentationStyle = .fullScreen
        presenter.present(host, animated: true)
        AnalyticsLoggerManager.logEvent(name: Event_sheet_view_prefix + sheetId.replacingOccurrences(of: "-", with: "_"))
        return true
    }
}
