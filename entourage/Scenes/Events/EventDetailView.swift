//
//  EventDetailView.swift
//  entourage
//
//  Page d'un événement en SwiftUI (change improve-event-journey), d'après les écrans
//  `V2-S01-Detail` (visiteur) et `V2-S01b-Inscrit` (inscrit) de la maquette Claude Design.
//  Remplace l'ancienne cellule EventDetailTopFullCell.
//

import SwiftUI
import UIKit

struct EventDetailView: View {
    @ObservedObject var model: EventDetailViewModel

    private let coverHeight: CGFloat = 220
    /// Vrai dès que la page a défilé : les boutons du haut reçoivent alors un fond de barre (ils ne recouvrent plus le texte).
    @State private var isScrolled = false

    var body: some View {
        ZStack(alignment: .top) {
            Color.white.ignoresSafeArea()

            VStack(spacing: 0) {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 0) {
                        cover
                        if model.event != nil { content }
                        // Le bouton du bas flotte sur la page, sur un bandeau blanc : de la place en fin de page pour que
                        // le dernier bloc puisse défiler au-dessus de lui (retour d'Alex, 10 décembre).
                        if model.event != nil && model.showsPrimaryButton {
                            Color.clear.frame(height: Self.bottomButtonRoom)
                        }
                    }
                    .background(EventPullToRefresh(onRefresh: model.actions.refresh, onScroll: { offset in
                        let scrolled = offset > 8
                        if scrolled != isScrolled { isScrolled = scrolled }
                    }))
                }
            }
            .ignoresSafeArea(edges: .top)
            .overlay(bottomBar, alignment: .bottom)

            if model.loadFailed { loadErrorView }

            topButtons
        }
    }

    /// Écran d'erreur standard quand l'événement ne se charge pas : « Erreur serveur » et « Réessayer ».
    private var loadErrorView: some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 36, weight: .medium))
                .foregroundColor(EventDetailStyle.orange)
                .accessibilityHidden(true)
            Text("event_detail_error_title".localized)
                .font(EventDetailStyle.quicksandBold(20))
                .foregroundColor(EventDetailStyle.ink)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("event_detail_error_title")
            Text("event_detail_error_text".localized)
                .font(EventDetailStyle.nunito(15))
                .foregroundColor(EventDetailStyle.muted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: model.actions.refresh) {
                Text("event_detail_error_retry".localized)
                    .font(EventDetailStyle.quicksandBold(14))
                    .foregroundColor(.white)
                    .padding(.horizontal, 32)
                    .frame(height: 48)
                    .background(Capsule().fill(EventDetailStyle.orange))
            }
            .buttonStyle(PlainButtonStyle())
            .padding(.top, 8)
            .accessibilityIdentifier("event_detail_error_retry")
        }
        .padding(.horizontal, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.white.ignoresSafeArea())
    }

    // MARK: En-tête

    private var cover: some View {
        ZStack(alignment: .bottom) {
            EventCoverImageView(url: model.coverURL, placeholderName: "placeholder_photo_group")
                .frame(height: coverHeight)
                .clipped()
            if model.isCanceled {
                Color.black.opacity(0.7)
                    .frame(height: coverHeight)
                canceledBanner
                    .padding(.horizontal, 12)
                    .padding(.bottom, 12)
            }
        }
        .frame(height: coverHeight)
        .accessibilityHidden(true)
    }

    private var canceledBanner: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text("event_canceled".localized)
                .font(Font(ApplicationTheme.getFontCourantBoldBlanc(size: 15).font))
                .foregroundColor(.white)
            Text("event_canceled_subtitle".localized)
                .font(EventDetailStyle.nunito(12))
                .foregroundColor(Color.white.opacity(0.75))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color(UIColor.appAnthracite)))
    }

    /// Retour à gauche ; partager et paramètres à droite. Toujours visibles, au-dessus de la page.
    private var topButtons: some View {
        HStack {
            roundButton(symbol: "chevron.left", label: "a11y_back".localized, identifier: "event_detail_back",
                        action: model.actions.back)
            Spacer()
            HStack(spacing: 8) {
                roundButton(symbol: "square.and.arrow.up", label: "event_detail_share_a11y".localized,
                            identifier: "event_detail_share", action: model.actions.share)
                    .opacity(model.event == nil ? 0 : 1)
                roundButton(symbol: "gearshape", label: "event_detail_settings_a11y".localized,
                            identifier: "event_detail_settings", action: model.actions.settings)
                    .opacity(model.event == nil ? 0 : 1)
            }
        }
        .padding(.horizontal, 20)
        // Barre compacte : sur un petit écran elle ne doit pas manger la page quand elle a son fond.
        .padding(.top, 4)
        .padding(.bottom, 6)
        .background(
            Color.white
                .shadow(color: Color.black.opacity(0.08), radius: 4, x: 0, y: 2)
                .ignoresSafeArea(edges: .top)
                .opacity(isScrolled ? 1 : 0)
        )
        .animation(.easeInOut(duration: 0.15), value: isScrolled)
        .overlay(
            // Repère pour les tests : « scrolled » dès que le fond de barre est affiché.
            Color.clear.frame(width: 1, height: 1)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(isScrolled ? "scrolled" : "top"))
                .accessibilityIdentifier("event_detail_top_bar_state"),
            alignment: .bottomTrailing)
    }

    private func roundButton(symbol: String, label: String, identifier: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(EventDetailStyle.ink)
                .frame(width: 33, height: 33)
                .background(Circle().fill(Color.white))
                .overlay(Circle().stroke(EventDetailStyle.roundButtonBorder, lineWidth: 1))
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityLabel(Text(label))
        .accessibilityIdentifier(identifier)
    }

    // MARK: Contenu

    private var content: some View {
        let blocks = model.blocks
        return VStack(alignment: .leading, spacing: 0) {
            Text(model.title)
                .font(EventDetailStyle.quicksandBold(24))
                .foregroundColor(model.isCanceled ? Color(UIColor.appGris112) : EventDetailStyle.ink)
                .lineSpacing(6)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("event_detail_title")
                .padding(.top, 20)

            infoList(blocks: blocks)
                .padding(.top, 16)

            if model.registrationStatus != .hidden && model.showsRegistrationBanner {
                EventRegistrationStatusView(status: model.registrationStatus,
                                            onUnregister: model.actions.unregister,
                                            onDismissToast: model.actions.dismissToast)
                    .padding(.horizontal, -20)
                    .padding(.top, 14)
            }

            if model.showsDiscussionCard { discussionCard.padding(.top, 20) }

            if let description = model.descriptionText {
                EventLinkedTextView(text: description, onOpenURL: model.actions.openURL)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 24)
            }

            if !model.tags.isEmpty {
                EventWrappingTags(tags: model.tags)
                    .padding(.top, 12)
            }

            if blocks.showsWelcomeGuarantee { guaranteeBlock(blocks: blocks).padding(.top, 20) }
            if blocks.showsBeforeTheEvent { beforeTheEventBlock(blocks: blocks).padding(.top, 20) }
            if blocks.showsGoodToKnow {
                goodToKnowBlock.padding(.top, (blocks.showsWelcomeGuarantee || blocks.showsBeforeTheEvent) ? 12 : 20)
            }

            if let coordinate = model.coordinate { map(coordinate).padding(.top, 20) }

            Color.clear.frame(height: 20)
        }
        .padding(.horizontal, 20)
    }

    // MARK: Liste d'infos

    private func infoList(blocks: EventDetailBlocks) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Button(action: model.actions.showMembers) {
                HStack(spacing: 12) {
                    HStack(spacing: -8) {
                        ForEach(Array(model.memberAvatars.enumerated()), id: \.offset) { _, avatar in
                            if let url = avatar.url {
                                ProfileImageView(urlString: url, size: CGSize(width: 28, height: 28))
                                    .frame(width: 28, height: 28)
                            } else {
                                // Sans photo : les initiales du participant, pas une pastille vide.
                                Text(avatar.initials.isEmpty ? "?" : avatar.initials)
                                    .font(EventDetailStyle.quicksandBold(11))
                                    .foregroundColor(Color(eventHex: "#C2410C"))
                                    .frame(width: 28, height: 28)
                                    .background(Circle().fill(Color(eventHex: "#FFEADC")))
                                    .overlay(Circle().stroke(Color.white, lineWidth: 1))
                                    .accessibilityHidden(true)
                            }
                        }
                    }
                    if model.hasMoreMembersThanAvatars {
                        Text("···").font(EventDetailStyle.nunitoBold(15)).kerning(1).accessibilityHidden(true)
                    }
                    Text(model.membersText).font(EventDetailStyle.nunito(15))
                }
                .foregroundColor(EventDetailStyle.ink)
            }
            .buttonStyle(PlainButtonStyle())
            .accessibilityIdentifier("event_detail_members")

            HStack(spacing: 12) {
                icon("calendar")
                Text(model.dateText)
                Image(systemName: "clock").foregroundColor(EventDetailStyle.orange).frame(width: 20).padding(.leading, 8)
                Text(model.timeText)
            }
            .font(EventDetailStyle.nunito(15))
            .foregroundColor(EventDetailStyle.ink)

            HStack(alignment: .top, spacing: 12) {
                icon(model.isOnline ? "globe" : "mappin.and.ellipse")
                Button(action: model.actions.showPlace) {
                    Text(model.addressText)
                        .font(EventDetailStyle.nunito(15))
                        .underline(!model.isCanceled)
                        .foregroundColor(EventDetailStyle.ink)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .buttonStyle(PlainButtonStyle())
                .disabled(model.isCanceled)
            }

            if let places = model.placesText {
                HStack(spacing: 12) {
                    icon("person.2")
                    Text(places).font(EventDetailStyle.nunito(15)).foregroundColor(EventDetailStyle.ink)
                }
            }

            if model.isReservedForWomen {
                Text("event_detail_reserved_female_label".localized)
                    .font(Font(ApplicationTheme.getFontQuickSandBold(size: 13)))
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .frame(height: 26)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color(UIColor.appViolet)))
            }

            if let organizer = model.organizerLine { organizerRow(organizer, blocks: blocks) }
        }
    }

    private func icon(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 16, weight: .medium))
            .foregroundColor(EventDetailStyle.orange)
            .frame(width: 20, height: 22)
            .accessibilityHidden(true)
    }

    private func organizerRow(_ organizer: String, blocks: EventDetailBlocks) -> some View {
        HStack(spacing: 12) {
            organizerAvatar
            VStack(alignment: .leading, spacing: 0) {
                Text(organizer).font(EventDetailStyle.nunito(15)).foregroundColor(EventDetailStyle.ink)
                if let association = model.associationLine {
                    Text(association).font(EventDetailStyle.nunito(15)).foregroundColor(EventDetailStyle.orange)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if blocks.showsWriteToOrganizer {
                Button(action: model.actions.writeToOrganizer) {
                    HStack(spacing: 6) {
                        Image(systemName: "bubble.left").font(.system(size: 14, weight: .medium)).foregroundColor(EventDetailStyle.orange)
                        Text("event_detail_write".localized).font(EventDetailStyle.quicksandBold(13))
                    }
                    .foregroundColor(EventDetailStyle.ink)
                    .padding(.horizontal, 14)
                    .frame(height: 36)
                    .background(Capsule().fill(Color.white))
                    .overlay(Capsule().stroke(EventDetailStyle.mapBorder, lineWidth: 1))
                }
                .buttonStyle(PlainButtonStyle())
                .accessibilityLabel(Text(String(format: "event_detail_write_a11y".localized, model.event?.author?.displayName ?? "")))
                .accessibilityIdentifier("event_detail_write")
            }
        }
    }

    /// Photo de l'organisateur ; sans photo, pastille avec ses initiales (Q7).
    @ViewBuilder
    private var organizerAvatar: some View {
        if let url = model.organizerAvatarURL, !url.isEmpty {
            ProfileImageView(urlString: url, size: CGSize(width: 28, height: 28))
                .frame(width: 28, height: 28)
                .accessibilityHidden(true)
        } else if !model.organizerInitials.isEmpty {
            Text(model.organizerInitials)
                .font(EventDetailStyle.quicksandBold(11))
                .foregroundColor(Color(eventHex: "#C2410C"))
                .frame(width: 28, height: 28)
                .background(Circle().fill(Color(eventHex: "#FFEADC")))
                .accessibilityHidden(true)
        } else {
            icon("person")
        }
    }

    // MARK: Discussion de groupe (inscrit)

    private var discussionCard: some View {
        Button(action: model.actions.showDiscussion) {
            HStack(spacing: 12) {
                Image(systemName: "person.2").font(.system(size: 20, weight: .medium)).foregroundColor(EventDetailStyle.orange)
                VStack(alignment: .leading, spacing: 0) {
                    Text("event_discussion_title".localized).font(EventDetailStyle.quicksandBold(14))
                    Text("event_discussion_desc".localized).font(EventDetailStyle.nunito(15))
                }
                .foregroundColor(EventDetailStyle.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                chevron(EventDetailStyle.orange)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(RoundedRectangle(cornerRadius: 20).fill(Color.white))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(EventDetailStyle.orange, lineWidth: 1))
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityIdentifier("event_detail_discussion")
    }

    private func chevron(_ color: Color) -> some View {
        Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundColor(color)
    }

    // MARK: La garantie conviviale (visiteur)

    private func guaranteeBlock(blocks: EventDetailBlocks) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("event_detail_guarantee_title".localized)
                .font(EventDetailStyle.quicksandBold(15))
                .foregroundColor(EventDetailStyle.ink)
                .accessibilityAddTraits(.isHeader)

            guaranteeRow(symbol: "gift", boldKey: "event_detail_guarantee_free", textKey: "event_detail_guarantee_free_desc")
            guaranteeRow(symbol: "heart", boldKey: "event_detail_guarantee_inclusive", textKey: "event_detail_guarantee_inclusive_desc")
            guaranteeRow(symbol: "bubble.left.and.bubble.right", boldKey: "event_detail_guarantee_friendly",
                         textKey: "event_detail_guarantee_friendly_desc")

            firstTimeBanner

            // Sans organisateur identifié, il n'y a personne à contacter.
            if blocks.showsContactOrganizer && model.hostName != nil { contactOrganizerRow }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16).fill(EventDetailStyle.softBackground))
    }

    /// « Une question, un besoin ? Contacter l'organisateur » : dans « La garantie conviviale » (visiteur)
    /// et dans « Avant l'événement » (inscrit).
    private var contactOrganizerRow: some View {
        HStack(spacing: 4) {
            Text("event_detail_contact_prompt".localized)
                .font(EventDetailStyle.nunito(13)).foregroundColor(EventDetailStyle.muted)
            Button(action: model.actions.writeToOrganizer) {
                Text("event_detail_contact_link".localized)
                    .font(EventDetailStyle.nunitoBold(13)).foregroundColor(EventDetailStyle.orange)
            }
            .buttonStyle(PlainButtonStyle())
            .accessibilityIdentifier("event_detail_contact_organizer")
        }
        .padding(.top, 2)
    }

    /// Bandeau « Première fois ? » (commentaire Jira EN-9906) : absent du markup de la maquette,
    /// placé sous les trois engagements, avec le lien vers la fiche « Comment ça se passe ».
    private var firstTimeBanner: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("event_detail_first_time_title".localized)
                .font(EventDetailStyle.quicksandBold(14)).foregroundColor(EventDetailStyle.ink)
            Text("event_detail_first_time_body".localized)
                .font(EventDetailStyle.nunito(13)).foregroundColor(EventDetailStyle.muted)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: { model.actions.openSheet("how-it-works") }) {
                Text("event_detail_first_time_link".localized)
                    .font(EventDetailStyle.nunitoBold(13)).foregroundColor(EventDetailStyle.orange)
            }
            .buttonStyle(PlainButtonStyle())
            .accessibilityIdentifier("event_detail_first_time_link")
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.white))
    }

    private func guaranteeRow(symbol: String, boldKey: String, textKey: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .medium))
                .foregroundColor(EventDetailStyle.orange)
                .frame(width: 36, height: 36)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.white))
                .accessibilityHidden(true)
            (Text(boldKey.localized).font(EventDetailStyle.nunitoBold(13)) + Text(textKey.localized).font(EventDetailStyle.nunito(13)))
                .foregroundColor(EventDetailStyle.ink)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: Avant l'événement (inscrit)

    /// Encart « Avant l'événement » d'après `V2-S01b-Inscrit` : trois conseils, le premier ouvre la discussion.
    private func beforeTheEventBlock(blocks: EventDetailBlocks) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("event_before_title".localized)
                .font(EventDetailStyle.quicksandBold(15))
                .foregroundColor(EventDetailStyle.ink)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("event_detail_before_title")

            Button(action: model.actions.showDiscussion) {
                HStack(spacing: 12) {
                    beforeTile { Image(systemName: "bubble.left").font(.system(size: 16, weight: .medium)).foregroundColor(EventDetailStyle.orange) }
                    beforeText(title: "event_before_intro_title".localized, text: "event_before_intro_desc".localized)
                    Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundColor(EventDetailStyle.faint)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(PlainButtonStyle())
            .accessibilityIdentifier("event_detail_before_intro")

            if let host = model.hostName {
                HStack(spacing: 12) {
                    beforeTile {
                        if let url = model.organizerAvatarURL, !url.isEmpty {
                            ProfileImageView(urlString: url, size: CGSize(width: 28, height: 28)).frame(width: 28, height: 28)
                        } else {
                            Image(systemName: "person.fill").font(.system(size: 16, weight: .medium)).foregroundColor(EventDetailStyle.orange)
                        }
                    }
                    beforeText(title: String(format: "event_before_host_title".localized, host), text: "event_before_host_desc".localized)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("event_detail_before_host")
            }

            HStack(spacing: 12) {
                beforeTile { Image(systemName: "heart").font(.system(size: 16, weight: .medium)).foregroundColor(EventDetailStyle.orange) }
                beforeText(title: "event_before_asis_title".localized, text: "event_before_asis_desc".localized)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("event_detail_before_asis")

            if blocks.showsContactOrganizer && model.hostName != nil { contactOrganizerRow }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16).fill(EventDetailStyle.softBackground))
    }

    private func beforeTile<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .frame(width: 36, height: 36)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.white))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .accessibilityHidden(true)
    }

    private func beforeText(title: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(EventDetailStyle.nunitoBold(14)).foregroundColor(EventDetailStyle.ink)
            Text(text).font(EventDetailStyle.nunito(12)).foregroundColor(EventDetailStyle.muted)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Bon à savoir

    private var goodToKnowBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("event_detail_good_to_know".localized)
                .font(EventDetailStyle.quicksandBold(15))
                .foregroundColor(EventDetailStyle.ink)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(Array(model.sheets.enumerated()), id: \.element.id) { index, sheet in
                    sheetRow(sheet, showsSeparator: index > 0)
                }
            }
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.white))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16).fill(EventDetailStyle.softBackground))
    }

    private func sheetRow(_ sheet: EventSheet, showsSeparator: Bool) -> some View {
        Button(action: { model.actions.openSheet(sheet.id) }) {
            HStack(spacing: 12) {
                Image(systemName: sheet.symbolName)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(Color(eventHex: sheet.tileForegroundHex))
                    .frame(width: 36, height: 36)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color(eventHex: sheet.tileBackgroundHex)))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Text(sheet.title).font(EventDetailStyle.nunitoBold(14)).foregroundColor(EventDetailStyle.ink)
                    Text(String(format: "event_sheet_read_time".localized, sheet.readMinutes))
                        .font(EventDetailStyle.nunito(12)).foregroundColor(EventDetailStyle.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                chevron(EventDetailStyle.orange)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
        .overlay(showsSeparator ? Rectangle().fill(EventDetailStyle.separator).frame(height: 1) : nil, alignment: .top)
        .accessibilityIdentifier("event_detail_sheet_\(sheet.id)")
    }

    // MARK: Carte

    private func map(_ coordinate: (latitude: Double, longitude: Double)) -> some View {
        EventMapView(latitude: coordinate.latitude, longitude: coordinate.longitude)
            .frame(height: 180)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(EventDetailStyle.mapBorder, lineWidth: 1))
            .contentShape(Rectangle())
            .onTapGesture { model.actions.showPlace() }
            .accessibilityLabel(Text("event_detail_map_a11y".localized))
    }

    // MARK: Bouton fixe du bas

    private var bottomBar: some View {
        let button = model.primaryButton
        return VStack(spacing: 0) {
            if model.event != nil && model.showsPrimaryButton {
                Button(action: model.actions.primaryAction) {
                    Text(button.title)
                        .font(EventDetailStyle.quicksandBold(14))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(Capsule().fill(button.isEnabled ? EventDetailStyle.orange : EventDetailStyle.disabledButton))
                        .contentShape(Capsule())
                }
                .buttonStyle(PlainButtonStyle())
                .disabled(!button.isEnabled)
                .accessibilityIdentifier("event_detail_primary_button")
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, Self.bottomButtonMargin)
                // Fond blanc plein : sur les petits iPhone (sans zone sûre en bas) le texte ne passe plus sous le bouton.
                .background(
                    Color.white
                        .shadow(color: Color.black.opacity(0.08), radius: 6, x: 0, y: -2)
                        .ignoresSafeArea(edges: .bottom)
                )
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// Distance entre le bouton du bas et le bas de l'écran (la zone sûre s'y ajoute).
    private static let bottomButtonMargin: CGFloat = 8
    /// Espace laissé en fin de page : bouton (48) + marges (10 + 8) + un peu d'air.
    private static let bottomButtonRoom: CGFloat = 76
}
