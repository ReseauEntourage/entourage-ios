//
//  EventJoinedView.swift
//  entourage
//
//  Écran de confirmation après « Participer » (change improve-event-journey, écran `S02-Inscription` de la
//  maquette) : photo et confettis, pastille de validation, titre accordé au genre, carte de l'événement avec
//  ajout au calendrier, puis un message de bienvenue à envoyer aux participants (ou « Plus tard »).
//

import SwiftUI
import UIKit

/// Données et état de l'écran. L'envoi du message est fourni par l'appelant (publication dans l'événement).
final class EventJoinedModel: ObservableObject {
    let coverURL: URL?
    let monthText: String
    let dayText: String
    let nameAndTime: String
    let address: String
    let title: String

    @Published var message: String
    @Published var isSending = false
    @Published var hasError = false

    /// Publie le message ; `completion(true)` au succès. Fourni par l'hôte.
    var send: (_ text: String, _ completion: @escaping (Bool) -> Void) -> Void = { _, completion in completion(false) }
    var close: () -> Void = {}
    var addToCalendar: () -> Void = {}

    init(event: Event, firstName: String?, gender: String?) {
        coverURL = event.metadata?.landscape_url.flatMap { URL(string: $0) }
        let start = Utils.getDateFromWSDateString(event.metadata?.starts_at)
        monthText = EventJoinedModel.month(of: start)
        dayText = EventJoinedModel.day(of: start)
        let time = event.startTimeFormatted
        nameAndTime = time.isEmpty ? (event.title ?? "") : "\(event.title ?? "") · \(time)"
        address = (event.isOnline ?? false) ? (event.onlineEventUrl ?? "") : (event.addressName ?? "")
        title = RegistrationWording.text("event_joined_title", gender: gender)
        message = EventJoinedModel.messageTemplate(firstName: firstName)
    }

    var canSend: Bool { !message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isSending }

    func submit() {
        guard canSend else { return }
        isSending = true
        hasError = false
        send(message.trimmingCharacters(in: .whitespacesAndNewlines)) { [weak self] success in
            guard let self = self else { return }
            self.isSending = false
            self.hasError = !success
        }
    }

    /// « Bonjour à tous ! Je m'appelle <Prénom> et j'ai hâte de vous rencontrer ! » ; sans prénom, la phrase sans nom.
    static func messageTemplate(firstName: String?) -> String {
        let name = (firstName ?? "").trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty, name != "-" else { return "event_joined_message_template_noname".localized }
        return String(format: "event_joined_message_template".localized, name)
    }

    private static func month(of date: Date?) -> String {
        guard let date = date else { return "" }
        let formatter = DateFormatter()
        formatter.locale = Locale.current
        formatter.setLocalizedDateFormatFromTemplate("MMM")
        return formatter.string(from: date).uppercased()
    }

    private static func day(of date: Date?) -> String {
        guard let date = date else { return "" }
        return String(Calendar.current.component(.day, from: date))
    }
}

struct EventJoinedView: View {
    @ObservedObject var model: EventJoinedModel

    private let pageBackground = Color(eventHex: "#FFFCFA")
    private let tileBackground = Color(eventHex: "#FEEAE3")
    private let photoHeight: CGFloat = 236

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                header
                VStack(spacing: 0) {
                    titleBlock
                    eventCard.padding(.top, 16)
                    meetBlock.padding(.top, 32)
                }
                .padding(.horizontal, 20)
                .padding(.top, 44)
                .padding(.bottom, 24)
            }
        }
        .background(pageBackground.edgesIgnoringSafeArea(.all))
    }

    // MARK: Photo, confettis, pastille

    private var header: some View {
        ZStack(alignment: .topLeading) {
            EventCoverImageView(url: model.coverURL, placeholderName: "placeholder_photo_group")
                .frame(height: photoHeight)
                .clipped()
            confetti
            HStack {
                Spacer()
                Button(action: model.close) {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(EventDetailStyle.ink)
                        .frame(width: 33, height: 33)
                        .background(Circle().fill(Color.white))
                        .overlay(Circle().stroke(EventDetailStyle.roundButtonBorder, lineWidth: 1))
                }
                .accessibility(label: Text("event_joined_close_a11y".localized))
                .accessibility(identifier: "event_joined_close")
            }
            .padding(.top, 16)
            .padding(.trailing, 20)
        }
        .frame(height: photoHeight)
        .clipShape(RoundedCornerShape(radius: 32, corners: [.bottomLeft, .bottomRight]))
        .overlay(
            ZStack {
                Circle().fill(EventDetailStyle.orange)
                Circle().stroke(pageBackground, lineWidth: 4)
                Image(systemName: "checkmark")
                    .font(.system(size: 26, weight: .heavy))
                    .foregroundColor(.white)
            }
            .frame(width: 64, height: 64)
            .offset(y: 32)
            .accessibility(identifier: "event_joined_check"),
            alignment: .bottom
        )
        .zIndex(1)
    }

    /// Disques et bâtonnets décoratifs de la maquette, positionnés depuis les coins de la photo.
    private var confetti: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack(alignment: .topLeading) {
                Circle().fill(Color(eventHex: "#FFC849")).frame(width: 12, height: 12).offset(x: 44, y: 34)
                capsule("#FF9739", width: 8, height: 20, angle: 35).offset(x: 92, y: 70)
                RoundedRectangle(cornerRadius: 2).fill(Color(eventHex: "#C0E9EA")).frame(width: 10, height: 10)
                    .rotationEffect(.degrees(20)).offset(x: 30, y: 120)
                Circle().fill(Color(eventHex: "#C0E9EA")).frame(width: 12, height: 12).offset(x: width - 40 - 12, y: 96)
                capsule("#FFC849", width: 8, height: 20, angle: -30).offset(x: width - 86 - 8, y: 150)
                Circle().fill(EventDetailStyle.orangeDark).frame(width: 9, height: 9).offset(x: 120, y: 160)
            }
        }
        .accessibility(hidden: true)
    }

    private func capsule(_ hex: String, width: CGFloat, height: CGFloat, angle: Double) -> some View {
        RoundedRectangle(cornerRadius: 4).fill(Color(eventHex: hex)).frame(width: width, height: height)
            .rotationEffect(.degrees(angle))
    }

    // MARK: Titre

    private var titleBlock: some View {
        VStack(spacing: 6) {
            Text(model.title)
                .font(EventDetailStyle.quicksandBold(24))
                .foregroundColor(EventDetailStyle.ink)
                .multilineTextAlignment(.center)
                .accessibility(addTraits: .isHeader)
                .accessibility(identifier: "event_joined_title")
            Text("event_joined_subtitle".localized)
                .font(EventDetailStyle.nunito(15))
                .foregroundColor(EventDetailStyle.muted)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 320)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Carte de l'événement

    private var eventCard: some View {
        HStack(spacing: 12) {
            VStack(spacing: 0) {
                Text(model.monthText)
                    .font(EventDetailStyle.nunitoBold(11))
                    .foregroundColor(EventDetailStyle.orangeDark)
                Text(model.dayText)
                    .font(EventDetailStyle.quicksandBold(20))
                    .foregroundColor(EventDetailStyle.ink)
            }
            .frame(width: 48, height: 52)
            .background(RoundedRectangle(cornerRadius: 12).fill(tileBackground))
            VStack(alignment: .leading, spacing: 0) {
                Text(model.nameAndTime)
                    .font(EventDetailStyle.nunitoBold(14))
                    .foregroundColor(EventDetailStyle.ink)
                    .lineLimit(2)
                Text(model.address)
                    .font(EventDetailStyle.nunito(12))
                    .foregroundColor(EventDetailStyle.muted)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
            Button(action: model.addToCalendar) {
                Image(systemName: "calendar.badge.plus")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(EventDetailStyle.orange)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(Color.white))
                    .overlay(Circle().stroke(EventDetailStyle.roundButtonBorder, lineWidth: 1))
            }
            .accessibility(label: Text("event_joined_add_calendar_a11y".localized))
            .accessibility(identifier: "event_joined_calendar")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color.white))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(EventDetailStyle.roundButtonBorder, lineWidth: 1))
    }

    // MARK: Faire connaissance

    private var meetBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("event_joined_meet_title".localized)
                    .font(EventDetailStyle.quicksandBold(15))
                    .foregroundColor(EventDetailStyle.ink)
                    .accessibility(addTraits: .isHeader)
                Text("event_joined_meet_subtitle".localized)
                    .font(EventDetailStyle.nunito(13))
                    .foregroundColor(EventDetailStyle.muted)
            }
            HStack(spacing: 6) {
                Image(systemName: "lightbulb")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(EventDetailStyle.orange)
                Text("event_joined_suggestion".localized)
                    .font(EventDetailStyle.nunitoBold(12))
                    .foregroundColor(EventDetailStyle.muted)
            }
            messageField
            if model.hasError {
                Text("event_joined_send_error".localized)
                    .font(EventDetailStyle.nunito(13))
                    .foregroundColor(Color(eventHex: "#C42B30"))
                    .accessibility(identifier: "event_joined_error")
            }
            Button(action: model.submit) {
                HStack(spacing: 8) {
                    if model.isSending {
                        ActivityIndicatorView()
                    } else {
                        Image(systemName: "paperplane")
                            .font(.system(size: 15, weight: .semibold))
                    }
                    Text("event_joined_send".localized)
                        .font(EventDetailStyle.quicksandBold(14))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(Capsule().fill(model.canSend || model.isSending ? EventDetailStyle.orange : EventDetailStyle.disabledButton))
            }
            .disabled(!model.canSend)
            .accessibility(identifier: "event_joined_send")
            Button(action: model.close) {
                Text("event_joined_later".localized)
                    .font(EventDetailStyle.nunitoSemiBold(14))
                    .foregroundColor(EventDetailStyle.muted)
                    .underline()
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
            }
            .frame(maxWidth: .infinity)
            .accessibility(identifier: "event_joined_later")
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16).fill(EventDetailStyle.softBackground))
    }

    /// Zone de texte de 72 pt au moins qui grandit avec le contenu (le TextEditor d'iOS 14 n'a pas de hauteur
    /// intrinsèque : on le double d'un texte invisible pour la mesurer).
    private var messageField: some View {
        ZStack(alignment: .topLeading) {
            Text(model.message + " ")
                .font(EventDetailStyle.nunito(14))
                .lineSpacing(3)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .opacity(0)
            TextEditor(text: $model.message)
                .font(EventDetailStyle.nunito(14))
                .foregroundColor(EventDetailStyle.ink)
                .padding(.horizontal, 9)
                .padding(.vertical, 2)
                .accessibility(identifier: "event_joined_message")
        }
        .frame(minHeight: 72)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.white))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(EventDetailStyle.roundButtonBorder, lineWidth: 1))
    }
}

/// Indicateur d'activité blanc (sur le bouton orange).
private struct ActivityIndicatorView: UIViewRepresentable {
    func makeUIView(context: Context) -> UIActivityIndicatorView {
        let view = UIActivityIndicatorView(style: .medium)
        view.color = .white
        view.startAnimating()
        return view
    }

    func updateUIView(_ uiView: UIActivityIndicatorView, context: Context) {}
}

/// Rectangle aux coins arrondis choisis (iOS 14 n'a pas UnevenRoundedRectangle).
struct RoundedCornerShape: Shape {
    var radius: CGFloat
    var corners: UIRectCorner

    func path(in rect: CGRect) -> Path {
        Path(UIBezierPath(roundedRect: rect, byRoundingCorners: corners, cornerRadii: CGSize(width: radius, height: radius)).cgPath)
    }
}
