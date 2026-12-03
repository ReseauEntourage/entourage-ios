//
//  HomeMyEventsCell.swift
//  entourage
//
//  Bloc « Mes événements » de la home (EN-9899) : les événements à venir auxquels le membre est inscrit, en défilement
//  horizontal, ou, quand il n'y en a aucun, une illustration, une phrase d'accroche et deux actions (jamais de titre orphelin).
//

import UIKit
import SDWebImage

// Dans une sous-classe d'UIControl, `Event` désigne `UIControl.Event` : on passe par `EntourageEvent`.
/// Carte d'un événement inscrit, au style de `HomeActionCell` (image à gauche, titre, puis date et lieu), avec le badge « ✓ Inscrit ».
final class HomeMyEventCardView: UIControl {

    private static let cardWidth: CGFloat = 290

    /// Même règle de lieu que `HomeCellEvent` (dernier élément de l'adresse) ; « En visio » pour un événement en ligne.
    static func placeText(for event: EntourageEvent) -> String {
        if event.isOnline == true { return "home_my_events_online".localized }
        if let last = event.addressName?.split(separator: ",").last {
            return String(last).trimmingCharacters(in: .whitespaces)
        }
        return event.addressName ?? ""
    }

    init(event: EntourageEvent) {
        super.init(frame: .zero)
        backgroundColor = .white
        layer.cornerRadius = 20
        layer.shadowColor = UIColor.appOrangeLight.withAlphaComponent(0.35).cgColor
        layer.shadowOpacity = 1
        layer.shadowOffset = CGSize(width: 1, height: 1)
        layer.shadowRadius = 4

        let image = UIImageView()
        image.contentMode = .scaleAspectFill
        image.clipsToBounds = true
        image.layer.cornerRadius = 8
        image.backgroundColor = .appBeige
        image.isUserInteractionEnabled = false
        image.translatesAutoresizingMaskIntoConstraints = false
        let placeholder = UIImage(named: "ic_placeholder_event")
        if let url = (event.metadata?.portrait_url ?? event.metadata?.landscape_url).flatMap({ $0.isEmpty ? nil : URL(string: $0) }) {
            image.sd_setImage(with: url, placeholderImage: placeholder) { img, error, _, _ in
                if error != nil || img == nil { image.image = placeholder }
            }
        } else {
            image.image = placeholder
        }

        let title = UILabel()
        title.text = event.title
        title.font = UIFontMetrics(forTextStyle: .subheadline).scaledFont(for: ApplicationTheme.getFontQuickSandBold(size: 14))
        title.adjustsFontForContentSizeCategory = true
        title.textColor = UIColor(hexString: "#1A1A1A")
        title.numberOfLines = 2

        let date = Self.detailLabel(event.startDateFormatted)
        let place = Self.detailLabel(Self.placeText(for: event))
        place.isHidden = (place.text ?? "").isEmpty

        let badge = Self.registeredBadge()
        let badgeRow = UIStackView(arrangedSubviews: [badge, UIView()])

        let texts = UIStackView(arrangedSubviews: [title, date, place, badgeRow])
        texts.axis = .vertical
        texts.spacing = 2
        texts.setCustomSpacing(6, after: place)
        texts.isUserInteractionEnabled = false

        let row = UIStackView(arrangedSubviews: [image, texts])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 12
        row.isUserInteractionEnabled = false
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)

        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: Self.cardWidth),
            image.widthAnchor.constraint(equalToConstant: 77),
            image.heightAnchor.constraint(equalToConstant: 77),
            row.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12),
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12)
        ])

        // Un seul élément VoiceOver : titre, date, lieu, puis l'état d'inscription.
        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityLabel = [event.title, event.startDateFormatted, Self.placeText(for: event), "home_my_events_badge_a11y".localized]
            .filter { !$0.isEmpty }
            .joined(separator: ". ")
        accessibilityIdentifier = "home_my_event_\(event.uid)"
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var isHighlighted: Bool {
        didSet { alpha = isHighlighted ? 0.7 : 1 }
    }

    private static func detailLabel(_ text: String) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = UIFontMetrics(forTextStyle: .caption1).scaledFont(for: ApplicationTheme.getFontNunitoRegular(size: 12))
        label.adjustsFontForContentSizeCategory = true
        label.textColor = UIColor(hexString: "#6D6C6C")
        label.numberOfLines = 2
        return label
    }

    private static func registeredBadge() -> UIView {
        let green = UIColor(named: "green_middle") ?? .appGreenLogout
        let label = UILabel()
        label.text = "home_my_events_badge".localized
        label.font = UIFontMetrics(forTextStyle: .caption1).scaledFont(for: ApplicationTheme.getFontNunitoBold(size: 11))
        label.adjustsFontForContentSizeCategory = true
        label.textColor = green
        label.translatesAutoresizingMaskIntoConstraints = false

        let badge = UIView()
        badge.backgroundColor = UIColor(named: "green_light") ?? .appBeigeLighter
        badge.layer.cornerRadius = 10
        badge.addSubview(label)
        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: badge.topAnchor, constant: 3),
            label.bottomAnchor.constraint(equalTo: badge.bottomAnchor, constant: -3),
            label.leadingAnchor.constraint(equalTo: badge.leadingAnchor, constant: 8),
            label.trailingAnchor.constraint(equalTo: badge.trailingAnchor, constant: -8)
        ])
        return badge
    }
}

final class HomeMyEventsCell: UITableViewCell {

    class var identifier: String { return String(describing: self) }

    var onEventTapped: ((Event) -> Void)?
    var onSeeEventsTapped: (() -> Void)?
    var onProposeEventTapped: (() -> Void)?

    private let ui_title = UILabel()
    private let ui_content = UIStackView()
    private var events = [Event]()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupUI()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupUI()
    }

    private func setupUI() {
        selectionStyle = .none
        contentView.backgroundColor = UIColor(named: "white_orange_home")

        ui_title.text = "home_my_events_title".localized
        // Même style que le titre de la zone « Pour vous aujourd'hui ».
        ui_title.font = UIFontMetrics(forTextStyle: .title3).scaledFont(for: ApplicationTheme.getFontQuickSandBold(size: 18))
        ui_title.adjustsFontForContentSizeCategory = true
        ui_title.textColor = UIColor(hexString: "#1A1A1A")
        ui_title.numberOfLines = 0
        ui_title.accessibilityTraits = .header

        ui_content.axis = .vertical

        let titleContainer = UIView()
        ui_title.translatesAutoresizingMaskIntoConstraints = false
        titleContainer.addSubview(ui_title)
        NSLayoutConstraint.activate([
            ui_title.topAnchor.constraint(equalTo: titleContainer.topAnchor),
            ui_title.bottomAnchor.constraint(equalTo: titleContainer.bottomAnchor),
            ui_title.leadingAnchor.constraint(equalTo: titleContainer.leadingAnchor, constant: 20),
            ui_title.trailingAnchor.constraint(equalTo: titleContainer.trailingAnchor, constant: -20)
        ])

        let stack = UIStackView(arrangedSubviews: [titleContainer, ui_content])
        stack.axis = .vertical
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 12),
            stack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -8),
            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor)
        ])
    }

    /// Liste vide : état vide (illustration, accroche, deux actions) ; sinon, toutes les cartes en défilement horizontal.
    func configure(events newEvents: [Event]) {
        events = newEvents
        ui_content.arrangedSubviews.forEach { $0.removeFromSuperview() }
        ui_content.addArrangedSubview(newEvents.isEmpty ? makeEmptyState() : makeCarousel(events: newEvents))
    }

    // MARK: - Carrousel

    private func makeCarousel(events: [Event]) -> UIView {
        let scroll = UIScrollView()
        scroll.showsHorizontalScrollIndicator = false
        scroll.clipsToBounds = false

        let cards = UIStackView()
        cards.axis = .horizontal
        cards.spacing = 12
        cards.alignment = .fill
        cards.translatesAutoresizingMaskIntoConstraints = false
        for (index, event) in events.enumerated() {
            let card = HomeMyEventCardView(event: event)
            card.tag = index
            card.addTarget(self, action: #selector(cardTapped(_:)), for: .touchUpInside)
            cards.addArrangedSubview(card)
        }
        scroll.addSubview(cards)

        // Marges verticales : l'ombre des cartes ne doit pas être rognée.
        NSLayoutConstraint.activate([
            cards.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 6),
            cards.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -6),
            cards.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor, constant: 20),
            cards.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor, constant: -20),
            scroll.heightAnchor.constraint(equalTo: scroll.contentLayoutGuide.heightAnchor)
        ])
        return scroll
    }

    @objc private func cardTapped(_ sender: UIControl) {
        guard sender.tag < events.count else { return }
        onEventTapped?(events[sender.tag])
    }

    // MARK: - État vide

    private func makeEmptyState() -> UIView {
        let illustration = UIImageView(image: UIImage(named: "ic_big_event_empty"))
        illustration.contentMode = .scaleAspectFit
        illustration.isAccessibilityElement = false
        illustration.heightAnchor.constraint(equalToConstant: 90).isActive = true

        let tagline = UILabel()
        tagline.text = "home_my_events_empty_tagline".localized
        tagline.font = UIFontMetrics(forTextStyle: .headline).scaledFont(for: ApplicationTheme.getFontQuickSandBold(size: 16))
        tagline.adjustsFontForContentSizeCategory = true
        tagline.textColor = UIColor(hexString: "#1A1A1A")
        tagline.textAlignment = .center
        tagline.numberOfLines = 0

        let primary = makeButton(title: "home_my_events_cta_discover".localized, isPrimary: true, action: #selector(seeEventsTapped))
        let secondary = makeButton(title: "home_my_events_cta_propose".localized, isPrimary: false, action: #selector(proposeEventTapped))

        let stack = UIStackView(arrangedSubviews: [illustration, tagline, primary, secondary])
        stack.axis = .vertical
        stack.spacing = 12
        stack.setCustomSpacing(16, after: tagline)
        stack.translatesAutoresizingMaskIntoConstraints = false

        // Carte au liseré des cartes de la home (outils solidaires, accès « Pour vous aujourd'hui »).
        let card = UIView()
        card.backgroundColor = .white
        card.layer.cornerRadius = 16
        card.layer.borderColor = UIColor.appBeige.cgColor
        card.layer.borderWidth = 1
        card.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 20),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -20),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -20)
        ])

        let container = UIView()
        card.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(card)
        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: container.topAnchor),
            card.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            card.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 20),
            card.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -20)
        ])
        return container
    }

    private func makeButton(title: String, isPrimary: Bool, action: Selector) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle(title, for: .normal)
        button.titleLabel?.font = ApplicationTheme.getFontQuickSandBold(size: 14)
        button.titleLabel?.adjustsFontForContentSizeCategory = true
        button.layer.cornerRadius = 25
        button.heightAnchor.constraint(greaterThanOrEqualToConstant: 50).isActive = true
        if isPrimary {
            button.backgroundColor = .appOrange
            button.setTitleColor(.white, for: .normal)
        } else {
            button.backgroundColor = .white
            button.setTitleColor(.appOrange, for: .normal)
            button.layer.borderColor = UIColor.appOrange.cgColor
            button.layer.borderWidth = 1
        }
        button.addTarget(self, action: action, for: .touchUpInside)
        return button
    }

    @objc private func seeEventsTapped() { onSeeEventsTapped?() }
    @objc private func proposeEventTapped() { onProposeEventTapped?() }
}
