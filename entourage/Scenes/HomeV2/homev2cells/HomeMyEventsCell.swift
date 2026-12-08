//
//  HomeMyEventsCell.swift
//  entourage
//
//  Bloc « Mes événements » de la home (EN-9899) : les événements à venir auxquels le membre est inscrit, en défilement
//  horizontal (avec un lien « Tout voir »), ou, quand il n'y en a aucun, une illustration, une accroche, une phrase
//  d'explication et deux actions (jamais de titre orphelin). Rendu aligné sur la maquette Claude Design.
//

import UIKit
import SDWebImage

private enum MyEventsStyle {
    static let ink = UIColor(hexString: "#222222")
    static let muted = UIColor(hexString: "#6A6A6A")
    static let badgeBackground = UIColor(hexString: "#DEF1E8")
    static let badgeText = UIColor(hexString: "#208054")
    static let imageTint = UIColor(hexString: "#FFEADC")
    static let orange = UIColor(hexString: "#FF9739")

    /// Ombre douce orangée des cartes de la home (`1px 1px 4px rgba(255,156,93,·)`).
    static func applyShadow(to layer: CALayer, alpha: CGFloat) {
        layer.shadowColor = UIColor(red: 255 / 255, green: 156 / 255, blue: 93 / 255, alpha: alpha).cgColor
        layer.shadowOpacity = 1
        layer.shadowOffset = CGSize(width: 1, height: 1)
        layer.shadowRadius = 4
    }
}

// Dans une sous-classe d'UIControl, `Event` désigne `UIControl.Event` : on passe par `EntourageEvent`.
/// Carte d'un événement inscrit (maquette EN-9899) : photo pleine hauteur à gauche (77 pt), puis, à droite, le badge « Inscrit »,
/// le titre (2 lignes), la date et l'heure, et le lieu (ou « En visio »).
final class HomeMyEventCardView: UIControl {

    private static let cardWidth: CGFloat = 270
    private static let imageWidth: CGFloat = 90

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
        backgroundColor = .clear
        layer.cornerRadius = 20
        MyEventsStyle.applyShadow(to: layer, alpha: 0.35)

        // Le contenu est rogné aux coins arrondis dans un conteneur interne : l'ombre reste sur la carte.
        let clip = UIView()
        clip.backgroundColor = .white
        clip.layer.cornerRadius = 20
        clip.clipsToBounds = true
        clip.isUserInteractionEnabled = false
        clip.translatesAutoresizingMaskIntoConstraints = false
        addSubview(clip)

        let image = Self.makeImageView(for: event)
        image.translatesAutoresizingMaskIntoConstraints = false

        let title = UILabel()
        title.text = event.title
        title.font = UIFontMetrics(forTextStyle: .subheadline).scaledFont(for: ApplicationTheme.getFontQuickSandBold(size: 14))
        title.adjustsFontForContentSizeCategory = true
        title.textColor = MyEventsStyle.ink
        title.numberOfLines = 2

        let date = Self.detailLabel(event.startDateFormatted)
        let placeText = Self.placeText(for: event)
        let place = Self.detailLabel(placeText)
        place.isHidden = placeText.isEmpty

        // Le badge garde sa taille naturelle : épinglé en haut à gauche de sa ligne, sans largeur à ne pas dépasser
        // (une UIStackView ne sait pas répartir la largeur entre deux vues sans taille intrinsèque, et étirait le badge).
        let badge = Self.registeredBadge()
        badge.translatesAutoresizingMaskIntoConstraints = false
        let badgeRow = UIView()
        badgeRow.addSubview(badge)
        NSLayoutConstraint.activate([
            badge.topAnchor.constraint(equalTo: badgeRow.topAnchor),
            badge.bottomAnchor.constraint(equalTo: badgeRow.bottomAnchor),
            badge.leadingAnchor.constraint(equalTo: badgeRow.leadingAnchor),
            badge.trailingAnchor.constraint(lessThanOrEqualTo: badgeRow.trailingAnchor)
        ])

        let texts = UIStackView(arrangedSubviews: [badgeRow, title, date, place])
        texts.axis = .vertical
        texts.spacing = 4
        texts.setCustomSpacing(6, after: badgeRow)
        texts.isUserInteractionEnabled = false
        texts.translatesAutoresizingMaskIntoConstraints = false

        // Les textes sont centrés dans la hauteur de la carte, que la photo remplit.
        let textContainer = UIView()
        textContainer.translatesAutoresizingMaskIntoConstraints = false
        textContainer.addSubview(texts)
        clip.addSubview(image)
        clip.addSubview(textContainer)

        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: Self.cardWidth),
            clip.topAnchor.constraint(equalTo: topAnchor),
            clip.bottomAnchor.constraint(equalTo: bottomAnchor),
            clip.leadingAnchor.constraint(equalTo: leadingAnchor),
            clip.trailingAnchor.constraint(equalTo: trailingAnchor),

            image.topAnchor.constraint(equalTo: clip.topAnchor),
            image.bottomAnchor.constraint(equalTo: clip.bottomAnchor),
            image.leadingAnchor.constraint(equalTo: clip.leadingAnchor),
            image.widthAnchor.constraint(equalToConstant: Self.imageWidth),

            textContainer.topAnchor.constraint(equalTo: clip.topAnchor),
            textContainer.bottomAnchor.constraint(equalTo: clip.bottomAnchor),
            textContainer.leadingAnchor.constraint(equalTo: image.trailingAnchor),
            textContainer.trailingAnchor.constraint(equalTo: clip.trailingAnchor),

            // Hauteur naturelle des textes, centrés dans la carte : l'espace en trop ne doit pas étirer le badge.
            texts.centerYAnchor.constraint(equalTo: textContainer.centerYAnchor),
            texts.topAnchor.constraint(greaterThanOrEqualTo: textContainer.topAnchor, constant: 12),
            texts.bottomAnchor.constraint(lessThanOrEqualTo: textContainer.bottomAnchor, constant: -12),
            texts.leadingAnchor.constraint(equalTo: textContainer.leadingAnchor, constant: 12),
            texts.trailingAnchor.constraint(equalTo: textContainer.trailingAnchor, constant: -12),
            heightAnchor.constraint(greaterThanOrEqualToConstant: 110)
        ])

        // Un seul élément VoiceOver : état d'inscription, titre, date, lieu.
        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityLabel = ["home_my_events_badge_a11y".localized, event.title, event.startDateFormatted, placeText]
            .filter { !$0.isEmpty }
            .joined(separator: ". ")
        accessibilityIdentifier = "home_my_event_\(event.uid)"
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var isHighlighted: Bool {
        didSet { alpha = isHighlighted ? 0.7 : 1 }
    }

    /// Photo de l'événement ; sans photo (ou en cas d'échec de chargement), un fond teinté avec un pictogramme.
    private static func makeImageView(for event: EntourageEvent) -> UIImageView {
        let image = UIImageView()
        image.contentMode = .scaleAspectFill
        image.clipsToBounds = true
        image.backgroundColor = MyEventsStyle.imageTint
        image.isUserInteractionEnabled = false
        image.isAccessibilityElement = false
        // La photo remplit la hauteur de la carte mais ne la décide pas : sans cela, sa hauteur naturelle (celle de
        // l'image téléchargée) rendait la carte très haute et étirait le badge « Inscrit ».
        image.setContentHuggingPriority(UILayoutPriority(1), for: .vertical)
        image.setContentCompressionResistancePriority(UILayoutPriority(1), for: .vertical)
        let fallback = placeholderIcon()
        func showFallback() {
            image.contentMode = .center
            image.image = fallback
        }
        if let url = (event.metadata?.portrait_url ?? event.metadata?.landscape_url).flatMap({ $0.isEmpty ? nil : URL(string: $0) }) {
            image.sd_setImage(with: url) { img, error, _, _ in
                if error != nil || img == nil { showFallback() }
            }
        } else {
            showFallback()
        }
        return image
    }

    private static func placeholderIcon() -> UIImage? {
        let config = UIImage.SymbolConfiguration(pointSize: 34, weight: .regular)
        return UIImage(systemName: "calendar", withConfiguration: config)?
            .withTintColor(MyEventsStyle.orange.withAlphaComponent(0.7), renderingMode: .alwaysOriginal)
    }

    private static func detailLabel(_ text: String) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = UIFontMetrics(forTextStyle: .caption1).scaledFont(for: ApplicationTheme.getFontNunitoRegular(size: 12))
        label.adjustsFontForContentSizeCategory = true
        label.textColor = MyEventsStyle.muted
        label.numberOfLines = 2
        return label
    }

    /// Pastille verte « ✓ Inscrit » (fond #DEF1E8, texte #208054).
    private static func registeredBadge() -> UIView {
        let check = UIImageView(image: UIImage(systemName: "checkmark",
                                               withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .heavy)))
        check.tintColor = MyEventsStyle.badgeText
        check.contentMode = .scaleAspectFit
        check.setContentHuggingPriority(.required, for: .horizontal)

        let label = UILabel()
        label.text = "home_my_events_badge".localized
        label.font = UIFontMetrics(forTextStyle: .caption2).scaledFont(for: ApplicationTheme.getFontNunitoBold(size: 12))
        label.adjustsFontForContentSizeCategory = true
        label.textColor = MyEventsStyle.badgeText

        let content = UIStackView(arrangedSubviews: [check, label])
        content.axis = .horizontal
        content.alignment = .center
        content.spacing = 4
        content.translatesAutoresizingMaskIntoConstraints = false

        let badge = UIView()
        badge.accessibilityIdentifier = "home_my_event_badge"
        badge.backgroundColor = MyEventsStyle.badgeBackground
        badge.layer.cornerRadius = 11
        badge.addSubview(content)
        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: badge.topAnchor, constant: 3),
            content.bottomAnchor.constraint(equalTo: badge.bottomAnchor, constant: -3),
            content.leadingAnchor.constraint(equalTo: badge.leadingAnchor, constant: 9),
            content.trailingAnchor.constraint(equalTo: badge.trailingAnchor, constant: -9)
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
    private let ui_see_all = UIButton(type: .system)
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

        // Lien « Tout voir » à droite du titre (affiché seulement quand il y a des événements).
        ui_see_all.setTitle("home_my_events_see_all".localized, for: .normal)
        ui_see_all.setTitleColor(MyEventsStyle.orange, for: .normal)
        ui_see_all.titleLabel?.font = UIFontMetrics(forTextStyle: .footnote).scaledFont(for: ApplicationTheme.getFontQuickSandBold(size: 13))
        ui_see_all.titleLabel?.adjustsFontForContentSizeCategory = true
        ui_see_all.setContentHuggingPriority(.required, for: .horizontal)
        ui_see_all.setContentCompressionResistancePriority(.required, for: .horizontal)
        ui_see_all.accessibilityIdentifier = "home_my_events_see_all"
        ui_see_all.addTarget(self, action: #selector(seeEventsTapped), for: .touchUpInside)

        ui_content.axis = .vertical

        let titleRow = UIStackView(arrangedSubviews: [ui_title, ui_see_all])
        titleRow.axis = .horizontal
        titleRow.alignment = .firstBaseline
        titleRow.spacing = 12
        let titleContainer = UIView()
        titleRow.translatesAutoresizingMaskIntoConstraints = false
        titleContainer.addSubview(titleRow)
        NSLayoutConstraint.activate([
            titleRow.topAnchor.constraint(equalTo: titleContainer.topAnchor),
            titleRow.bottomAnchor.constraint(equalTo: titleContainer.bottomAnchor),
            titleRow.leadingAnchor.constraint(equalTo: titleContainer.leadingAnchor, constant: 20),
            titleRow.trailingAnchor.constraint(equalTo: titleContainer.trailingAnchor, constant: -20)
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

    /// Liste vide : état vide (illustration, accroche, explication, deux actions) ; sinon, toutes les cartes en défilement horizontal.
    func configure(events newEvents: [Event]) {
        events = newEvents
        ui_see_all.isHidden = newEvents.isEmpty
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
        cards.spacing = 10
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
        let illustration = UIImageView(image: Self.emptyIllustration())
        illustration.contentMode = .scaleAspectFit
        illustration.isAccessibilityElement = false
        illustration.translatesAutoresizingMaskIntoConstraints = false
        illustration.widthAnchor.constraint(equalToConstant: 64).isActive = true
        illustration.heightAnchor.constraint(equalToConstant: 64).isActive = true

        let tagline = UILabel()
        tagline.text = "home_my_events_empty_tagline".localized
        tagline.font = UIFontMetrics(forTextStyle: .subheadline).scaledFont(for: ApplicationTheme.getFontQuickSandBold(size: 15))
        tagline.adjustsFontForContentSizeCategory = true
        tagline.textColor = MyEventsStyle.ink
        tagline.textAlignment = .center
        tagline.numberOfLines = 0

        let subtitle = UILabel()
        subtitle.text = "home_my_events_empty_subtitle".localized
        subtitle.font = UIFontMetrics(forTextStyle: .footnote).scaledFont(for: ApplicationTheme.getFontNunitoRegular(size: 13))
        subtitle.adjustsFontForContentSizeCategory = true
        subtitle.textColor = MyEventsStyle.muted
        subtitle.textAlignment = .center
        subtitle.numberOfLines = 0

        let primary = UIButton(type: .system)
        primary.setTitle("home_my_events_cta_discover".localized, for: .normal)
        primary.titleLabel?.font = ApplicationTheme.getFontQuickSandBold(size: 14)
        primary.titleLabel?.adjustsFontForContentSizeCategory = true
        primary.backgroundColor = .appOrange
        primary.setTitleColor(.white, for: .normal)
        primary.layer.cornerRadius = 22
        primary.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        primary.addTarget(self, action: #selector(seeEventsTapped), for: .touchUpInside)

        // CTA secondaire : simple lien orange, comme dans la maquette.
        let secondary = UIButton(type: .system)
        secondary.setTitle("home_my_events_cta_propose".localized, for: .normal)
        secondary.setTitleColor(MyEventsStyle.orange, for: .normal)
        secondary.titleLabel?.font = ApplicationTheme.getFontNunitoBold(size: 13)
        secondary.titleLabel?.adjustsFontForContentSizeCategory = true
        secondary.heightAnchor.constraint(greaterThanOrEqualToConstant: 36).isActive = true
        secondary.addTarget(self, action: #selector(proposeEventTapped), for: .touchUpInside)

        // L'illustration reste centrée malgré l'alignement `fill` de la pile.
        let illustrationRow = UIView()
        illustrationRow.addSubview(illustration)
        NSLayoutConstraint.activate([
            illustration.topAnchor.constraint(equalTo: illustrationRow.topAnchor),
            illustration.bottomAnchor.constraint(equalTo: illustrationRow.bottomAnchor),
            illustration.centerXAnchor.constraint(equalTo: illustrationRow.centerXAnchor)
        ])

        let stack = UIStackView(arrangedSubviews: [illustrationRow, tagline, subtitle, primary, secondary])
        stack.axis = .vertical
        stack.alignment = .fill
        stack.spacing = 6
        stack.setCustomSpacing(10, after: illustrationRow)
        stack.setCustomSpacing(14, after: subtitle)
        stack.setCustomSpacing(8, after: primary)
        stack.translatesAutoresizingMaskIntoConstraints = false

        // Carte aux angles arrondis à 20 pt et à l'ombre orangée de la maquette.
        let card = UIView()
        card.backgroundColor = .white
        card.layer.cornerRadius = 20
        MyEventsStyle.applyShadow(to: card.layer, alpha: 0.22)
        card.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 16),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -16),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -20)
        ])

        let container = UIView()
        card.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(card)
        // Marges verticales : l'ombre de la carte ne doit pas être rognée.
        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: container.topAnchor, constant: 6),
            card.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -6),
            card.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 20),
            card.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -20)
        ])
        return container
    }

    /// Calendrier stylisé de la maquette « Home — Mes événements (vide) » (viewBox 96×96), dessiné en code.
    private static func emptyIllustration() -> UIImage {
        let side: CGFloat = 96
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: side, height: side))
        return renderer.image { _ in
            func fill(_ hex: String, alpha: CGFloat = 1, _ path: UIBezierPath) {
                UIColor(hexString: hex).withAlphaComponent(alpha).setFill()
                path.fill()
            }
            func rounded(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> UIBezierPath {
                UIBezierPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r)
            }
            fill("#FFF5EB", UIBezierPath(ovalIn: CGRect(x: 4, y: 4, width: 88, height: 88)))
            fill("#FFEADC", rounded(22, 28, 52, 42, 8))
            fill("#FF9739", rounded(22, 28, 52, 14, 8))
            fill("#FF9739", UIBezierPath(rect: CGRect(x: 22, y: 38, width: 52, height: 4)))
            for x: CGFloat in [30, 44, 58] { fill("#FF9739", alpha: 0.4, rounded(x, 50, 8, 6, 2)) }
            for x: CGFloat in [30, 44] { fill("#FF9739", alpha: 0.25, rounded(x, 62, 8, 6, 2)) }
            fill("#222222", alpha: 0.25, rounded(34, 22, 4, 12, 2))
            fill("#222222", alpha: 0.25, rounded(58, 22, 4, 12, 2))
            fill("#FFC849", UIBezierPath(ovalIn: CGRect(x: 68, y: 26, width: 8, height: 8)))
            let spark = UIBezierPath()
            spark.move(to: CGPoint(x: 72, y: 26)); spark.addLine(to: CGPoint(x: 72, y: 34))
            spark.move(to: CGPoint(x: 68, y: 30)); spark.addLine(to: CGPoint(x: 76, y: 30))
            spark.lineWidth = 1.5
            spark.lineCapStyle = .round
            UIColor.white.setStroke()
            spark.stroke()
        }
    }

    @objc private func seeEventsTapped() { onSeeEventsTapped?() }
    @objc private func proposeEventTapped() { onProposeEventTapped?() }
}
