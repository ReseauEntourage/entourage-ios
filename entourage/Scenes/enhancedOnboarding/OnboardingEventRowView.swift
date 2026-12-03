//
//  OnboardingEventRowView.swift
//  entourage
//
//  Mini-card d'événement de l'écran de fin d'onboarding (EN-9894), au style des lignes
//  de la zone « Pour vous aujourd'hui » de la home (ExplorerRowView).
//

import UIKit

// Dans une sous-classe d'UIControl, `Event` désigne `UIControl.Event`.
typealias EntourageEvent = Event

final class OnboardingEventRowView: UIControl {

    /// « Sam. 30 Nov, 12:00 », suivi de « · En ligne » pour un événement en ligne.
    static func contextText(for event: EntourageEvent) -> String {
        let date = event.startDateFormatted
        guard event.isOnline == true else { return date }
        return "\(date) · \("onboarding_outings_end_online_tag".localized)"
    }

    init(event: EntourageEvent) {
        super.init(frame: .zero)
        backgroundColor = .white
        layer.cornerRadius = 16
        layer.borderColor = UIColor.appBeige.cgColor
        layer.borderWidth = 1

        let iconBackground = UIView()
        iconBackground.backgroundColor = UIColor(hexString: "#FFF1E3")
        iconBackground.layer.cornerRadius = 12
        iconBackground.isUserInteractionEnabled = false
        iconBackground.translatesAutoresizingMaskIntoConstraints = false
        // Icône vectorielle teintée en orange du design system (l'émoji affichait un « 17 » fixe, trompeur).
        let icon = UIImageView(image: UIImage(named: "onboarding_event_calendar")?.withRenderingMode(.alwaysTemplate))
        icon.tintColor = UIColor.appOrange
        icon.contentMode = .scaleAspectFit
        icon.isAccessibilityElement = false
        icon.translatesAutoresizingMaskIntoConstraints = false
        iconBackground.addSubview(icon)

        let title = UILabel()
        title.text = event.title
        title.font = UIFontMetrics(forTextStyle: .subheadline).scaledFont(for: ApplicationTheme.getFontNunitoSemiBold(size: 14))
        title.adjustsFontForContentSizeCategory = true
        title.textColor = UIColor(hexString: "#1A1A1A")
        title.numberOfLines = 3

        let context = UILabel()
        context.text = Self.contextText(for: event)
        context.font = UIFontMetrics(forTextStyle: .caption1).scaledFont(for: ApplicationTheme.getFontNunitoRegular(size: 12))
        context.adjustsFontForContentSizeCategory = true
        context.textColor = UIColor(hexString: "#6D6C6C")
        context.numberOfLines = 2

        let chevron = UILabel()
        chevron.text = "›"
        chevron.font = ApplicationTheme.getFontNunitoBold(size: 22)
        chevron.textColor = UIColor(hexString: "#FF9739")
        chevron.setContentHuggingPriority(.required, for: .horizontal)
        chevron.setContentCompressionResistancePriority(.required, for: .horizontal)

        let texts = UIStackView(arrangedSubviews: [title, context])
        texts.axis = .vertical
        let row = UIStackView(arrangedSubviews: [iconBackground, texts, chevron])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 12
        row.isUserInteractionEnabled = false
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)

        NSLayoutConstraint.activate([
            iconBackground.widthAnchor.constraint(equalToConstant: 40),
            iconBackground.heightAnchor.constraint(equalToConstant: 40),
            icon.widthAnchor.constraint(equalToConstant: 22),
            icon.heightAnchor.constraint(equalToConstant: 22),
            icon.centerXAnchor.constraint(equalTo: iconBackground.centerXAnchor),
            icon.centerYAnchor.constraint(equalTo: iconBackground.centerYAnchor),
            row.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12),
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
            heightAnchor.constraint(greaterThanOrEqualToConstant: 56)
        ])

        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityLabel = [event.title, Self.contextText(for: event)].joined(separator: ". ")
        accessibilityIdentifier = "onboarding_outings_end_event_\(event.uid)"
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var isHighlighted: Bool {
        didSet { alpha = isHighlighted ? 0.7 : 1 }
    }
}
