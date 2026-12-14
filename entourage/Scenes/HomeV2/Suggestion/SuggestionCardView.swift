//
//  SuggestionCardView.swift
//  entourage
//
//  Card « Votre prochain pas » : un conteneur polymorphe (EN-9483).
//  Anatomie commune : badge de type · bouton ⓘ · média optionnel · titre ·
//  1 à 3 lignes de méta optionnelles · action principale · action secondaire.
//

import UIKit
import SDWebImage

extension SuggestionType {
    var badgeColor: UIColor {
        switch self {
        case .action: return UIColor(hexString: "#D53F00")
        case .contentPath: return UIColor(hexString: "#2F6DB5")
        case .outing: return UIColor(hexString: "#FF9739")
        case .neighborhood, .postMessage: return UIColor(hexString: "#1E7F51")
        case .connexion: return UIColor(hexString: "#47A8B9")
        case .poi: return UIColor(hexString: "#B84D0E")
        case .smalltalk: return UIColor(hexString: "#5B4BB7")
        case .becomeAmbassador: return UIColor(hexString: "#8A5A00")
        }
    }

    var thumbBackground: UIColor {
        switch self {
        case .action: return UIColor(hexString: "#FEEAE3")
        case .contentPath, .poi: return UIColor(hexString: "#EAF2FB")
        case .outing: return UIColor(hexString: "#FDDCD0")
        case .neighborhood, .postMessage: return UIColor(hexString: "#DEF1E8")
        case .connexion: return UIColor(hexString: "#ECF8FB")
        case .smalltalk: return UIColor(hexString: "#EEEAFB")
        case .becomeAmbassador: return UIColor(hexString: "#FFF1D6")
        }
    }

    /// Repli quand le moteur ne fournit pas de média (photo / avatar absent).
    var fallbackEmoji: String {
        switch self {
        case .action: return "🤝"
        case .contentPath: return "📘"
        case .outing: return "📅"
        case .neighborhood: return "👥"
        case .connexion: return "👋"
        case .poi: return "📍"
        case .smalltalk: return "💬"
        case .postMessage: return "✉️"
        case .becomeAmbassador: return "🌟"
        }
    }

    var badgeKey: String { "suggestion_badge_\(rawValue)" }
}

extension SuggestionCard {
    /// Badge de la card : « Poster un message » distingue le groupe de voisins du groupe thématique rejoint.
    var badgeKey: String {
        if type == .postMessage {
            return isNational ? "suggestion_badge_post_message_group" : "suggestion_badge_post_message"
        }
        return type.badgeKey
    }

    /// Texte lu par VoiceOver pour le contenu de la card, dans l'ordre d'Android : type, puces (visio, quartier,
    /// national), auteur, titre, texte, informations.
    var accessibilityReadout: String {
        var parts = [badgeKey.localized]
        if isRemote { parts.append("suggestion_chip_remote".localized) }
        if let chip = chip, !chip.isEmpty { parts.append(chip) }
        if let author = authorName, !author.isEmpty, type != .connexion { parts.append(author) }
        parts.append(title)
        if let body = body, !body.isEmpty { parts.append(body) }
        parts.append(contentsOf: metas.map { $0.text })
        return parts.joined(separator: ". ")
    }
}

extension SuggestionCTA {
    var titleKey: String {
        switch self {
        case .answer: return "suggestion_cta_answer"
        case .read: return "suggestion_cta_read"
        case .participate: return "suggestion_cta_participate"
        case .register: return "suggestion_cta_register"
        case .join: return "suggestion_cta_join"
        case .sayHello: return "suggestion_cta_say_hello"
        case .seePlace: return "suggestion_cta_see_place"
        case .smallTalk: return "suggestion_cta_smalltalk"
        case .writeMessage: return "suggestion_cta_write_message"
        case .becomeAmbassador: return "suggestion_cta_become_ambassador"
        }
    }
}

final class SuggestionCardView: UIView {

    var onInfoTapped: (() -> Void)?
    var onPrimaryTapped: (() -> Void)?
    var onLaterTapped: (() -> Void)?
    /// Tap sur le corps de la card : ouvre le détail, comme les lignes de l'Explorer.
    var onBodyTapped: (() -> Void)?

    private let ui_badge_stack = UIStackView()
    private let ui_info_button = ExpandedHitAreaButton(type: .custom)
    /// Zone tactile du bouton « ? » : elle reste réservée même sans bouton, pour garder la hauteur de la card.
    private let ui_info_container = UIView()
    private let ui_media = UIView()
    private let ui_media_label = UILabel()
    /// Photo de profil de l'auteur d'une entraide, posée au-dessus des initiales (décorative : le nom est déjà lu).
    private let ui_media_image = UIImageView()
    /// Photo demandée pour la card affichée : écarte la réponse tardive d'un chargement devenu obsolète.
    private var mediaPhotoURL: URL?
    private let ui_author = UILabel()
    private let ui_title = UILabel()
    private let ui_body = UILabel()
    private let ui_metas_stack = UIStackView()
    private let ui_primary = PillButton(type: .custom)
    private let ui_later = PillButton(type: .custom)
    private let ui_content = UIView()
    private let ui_actions = UIStackView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupUI()
    }

    // MARK: Setup

    private func scaled(_ font: UIFont, style: UIFont.TextStyle) -> UIFont {
        return UIFontMetrics(forTextStyle: style).scaledFont(for: font)
    }

    private func setupUI() {
        backgroundColor = UIColor(hexString: "#FEEAE3")
        layer.cornerRadius = 16

        ui_badge_stack.axis = .horizontal
        ui_badge_stack.spacing = 6
        ui_badge_stack.alignment = .center

        ui_info_button.setTitle("?", for: .normal)
        ui_info_button.setTitleColor(UIColor(hexString: "#D53F00"), for: .normal)
        ui_info_button.titleLabel?.font = UIFont.systemFont(ofSize: 15, weight: .bold)
        ui_info_button.backgroundColor = UIColor(red: 1, green: 149 / 255, blue: 57 / 255, alpha: 0.18)
        ui_info_button.layer.cornerRadius = 15
        ui_info_button.addTarget(self, action: #selector(infoTapped), for: .touchUpInside)
        ui_info_button.isAccessibilityElement = true
        ui_info_button.accessibilityLabel = "suggestion_why_a11y".localized
        ui_info_button.accessibilityTraits = .button
        ui_info_button.accessibilityIdentifier = "suggestion_info_button"

        // Zone tactile de 48 pt (comme Android) autour du cercle visuel de 30 pt.
        let infoHit = ui_info_container
        infoHit.translatesAutoresizingMaskIntoConstraints = false
        ui_info_button.translatesAutoresizingMaskIntoConstraints = false
        infoHit.addSubview(ui_info_button)
        let infoTap = UIButton(type: .custom)
        infoTap.translatesAutoresizingMaskIntoConstraints = false
        infoTap.addTarget(self, action: #selector(infoTapped), for: .touchUpInside)
        infoTap.isAccessibilityElement = false
        infoHit.addSubview(infoTap)
        NSLayoutConstraint.activate([
            infoHit.widthAnchor.constraint(equalToConstant: 48),
            infoHit.heightAnchor.constraint(equalToConstant: 48),
            ui_info_button.widthAnchor.constraint(equalToConstant: 30),
            ui_info_button.heightAnchor.constraint(equalToConstant: 30),
            ui_info_button.centerXAnchor.constraint(equalTo: infoHit.centerXAnchor),
            ui_info_button.centerYAnchor.constraint(equalTo: infoHit.centerYAnchor),
            infoTap.topAnchor.constraint(equalTo: infoHit.topAnchor),
            infoTap.bottomAnchor.constraint(equalTo: infoHit.bottomAnchor),
            infoTap.leadingAnchor.constraint(equalTo: infoHit.leadingAnchor),
            infoTap.trailingAnchor.constraint(equalTo: infoHit.trailingAnchor)
        ])

        let topRow = UIStackView(arrangedSubviews: [ui_badge_stack, UIView(), infoHit])
        topRow.axis = .horizontal
        topRow.alignment = .center
        topRow.spacing = 0

        ui_media.layer.cornerRadius = 12
        ui_media.translatesAutoresizingMaskIntoConstraints = false
        ui_media_label.translatesAutoresizingMaskIntoConstraints = false
        ui_media_label.textAlignment = .center
        ui_media.addSubview(ui_media_label)
        // La photo épouse le rond du média (le rayon est posé dans `configure`) ; transparente tant qu'elle
        // n'est pas chargée, pour que les initiales servent de placeholder.
        ui_media.clipsToBounds = true
        ui_media_image.translatesAutoresizingMaskIntoConstraints = false
        ui_media_image.contentMode = .scaleAspectFill
        ui_media_image.clipsToBounds = true
        ui_media_image.isHidden = true
        ui_media_image.isAccessibilityElement = false
        ui_media_image.accessibilityIdentifier = "suggestion_media_photo"
        ui_media_label.accessibilityIdentifier = "suggestion_media_label"
        ui_media.addSubview(ui_media_image)
        NSLayoutConstraint.activate([
            ui_media.widthAnchor.constraint(equalToConstant: 52),
            ui_media.heightAnchor.constraint(equalToConstant: 52),
            ui_media_label.centerXAnchor.constraint(equalTo: ui_media.centerXAnchor),
            ui_media_label.centerYAnchor.constraint(equalTo: ui_media.centerYAnchor),
            ui_media_image.topAnchor.constraint(equalTo: ui_media.topAnchor),
            ui_media_image.bottomAnchor.constraint(equalTo: ui_media.bottomAnchor),
            ui_media_image.leadingAnchor.constraint(equalTo: ui_media.leadingAnchor),
            ui_media_image.trailingAnchor.constraint(equalTo: ui_media.trailingAnchor)
        ])

        ui_author.font = scaled(ApplicationTheme.getFontNunitoSemiBold(size: 13), style: .footnote)
        ui_author.textColor = UIColor(hexString: "#363636")
        ui_author.numberOfLines = 1
        ui_author.adjustsFontForContentSizeCategory = true

        // Champs libres : nombre de lignes borné, texte brut, jamais reformulé.
        // Titre de la card : Quicksand Bold (police des titres de l'app), le reste de la card est en Nunito.
        ui_title.font = scaled(ApplicationTheme.getFontQuickSandBold(size: 17), style: .headline)
        ui_title.textColor = UIColor(hexString: "#1A1A1A")
        ui_title.numberOfLines = 3
        ui_title.adjustsFontForContentSizeCategory = true

        ui_body.font = scaled(ApplicationTheme.getFontNunitoRegular(size: 13), style: .footnote)
        ui_body.textColor = UIColor(hexString: "#6D6C6C")
        ui_body.numberOfLines = 4
        ui_body.adjustsFontForContentSizeCategory = true

        ui_metas_stack.axis = .vertical
        ui_metas_stack.spacing = 2

        // Espacements d'Android : titre → texte 6, texte → informations 4, informations entre elles 2.
        let textStack = UIStackView(arrangedSubviews: [ui_author, ui_title, ui_body, ui_metas_stack])
        textStack.axis = .vertical
        textStack.spacing = 0
        textStack.setCustomSpacing(6, after: ui_title)
        textStack.setCustomSpacing(4, after: ui_body)

        let mediaRow = UIStackView(arrangedSubviews: [ui_media, textStack])
        mediaRow.axis = .horizontal
        mediaRow.alignment = .top
        mediaRow.spacing = 12

        // Zone « contenu » : un seul élément de lecture VoiceOver (type, titre, méta).
        ui_content.addSubview(mediaRow)
        mediaRow.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            mediaRow.topAnchor.constraint(equalTo: ui_content.topAnchor),
            mediaRow.bottomAnchor.constraint(equalTo: ui_content.bottomAnchor),
            mediaRow.leadingAnchor.constraint(equalTo: ui_content.leadingAnchor),
            // 12 de plus qu'au bord de la card, comme Android (la rangée média + texte n'atteint pas le bord).
            mediaRow.trailingAnchor.constraint(equalTo: ui_content.trailingAnchor, constant: -12)
        ])
        ui_content.isAccessibilityElement = true
        ui_content.accessibilityTraits = .button
        ui_content.accessibilityHint = "suggestion_body_a11y_hint".localized
        ui_content.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(bodyTapped)))

        ui_primary.backgroundColor = .appOrange
        ui_primary.setTitleColor(.white, for: .normal)
        ui_primary.titleLabel?.font = scaled(ApplicationTheme.getFontNunitoBold(size: 14), style: .callout)
        ui_primary.titleLabel?.adjustsFontForContentSizeCategory = true
        ui_primary.titleLabel?.numberOfLines = 2
        ui_primary.titleLabel?.textAlignment = .center
        // Coins en pilule (32 plafonné à la demi-hauteur) : posés dans `layoutSubviews`.
        ui_primary.contentEdgeInsets = UIEdgeInsets(top: 10, left: 16, bottom: 10, right: 16)
        ui_primary.addTarget(self, action: #selector(primaryTapped), for: .touchUpInside)
        ui_primary.accessibilityIdentifier = "suggestion_primary_button"

        ui_later.setTitle("suggestion_later".localized, for: .normal)
        ui_later.setTitleColor(UIColor(hexString: "#363636"), for: .normal)
        ui_later.titleLabel?.font = scaled(ApplicationTheme.getFontNunitoSemiBold(size: 13), style: .footnote)
        ui_later.titleLabel?.adjustsFontForContentSizeCategory = true
        ui_later.layer.borderWidth = 1
        ui_later.layer.borderColor = UIColor(hexString: "#D9D9D9").cgColor
        ui_later.contentEdgeInsets = UIEdgeInsets(top: 10, left: 16, bottom: 10, right: 16)
        ui_later.setContentHuggingPriority(.required, for: .horizontal)
        ui_later.addTarget(self, action: #selector(laterTapped), for: .touchUpInside)
        ui_later.accessibilityIdentifier = "suggestion_later_button"

        ui_actions.addArrangedSubview(ui_primary)
        ui_actions.addArrangedSubview(ui_later)
        ui_actions.axis = .horizontal
        ui_actions.spacing = 10
        ui_actions.alignment = .fill
        ui_actions.distribution = .fill
        ui_actions.translatesAutoresizingMaskIntoConstraints = false
        ui_primary.setContentHuggingPriority(.defaultLow, for: .horizontal)

        // Les boutons gardent 12 de marge de plus au bord droit, comme Android.
        let actionsWrapper = UIView()
        actionsWrapper.addSubview(ui_actions)
        NSLayoutConstraint.activate([
            ui_actions.topAnchor.constraint(equalTo: actionsWrapper.topAnchor),
            ui_actions.bottomAnchor.constraint(equalTo: actionsWrapper.bottomAnchor),
            ui_actions.leadingAnchor.constraint(equalTo: actionsWrapper.leadingAnchor),
            ui_actions.trailingAnchor.constraint(equalTo: actionsWrapper.trailingAnchor, constant: -12)
        ])

        // Marges et espacements d'Android : 18 / 6 / 6 / 18, rien entre la rangée du haut et le contenu, 16 avant les boutons.
        let root = UIStackView(arrangedSubviews: [topRow, ui_content, actionsWrapper])
        root.axis = .vertical
        root.spacing = 0
        root.setCustomSpacing(16, after: ui_content)
        root.translatesAutoresizingMaskIntoConstraints = false
        addSubview(root)
        NSLayoutConstraint.activate([
            root.topAnchor.constraint(equalTo: topAnchor, constant: 6),
            root.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -18),
            root.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 18),
            root.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            ui_primary.heightAnchor.constraint(greaterThanOrEqualToConstant: 48),
            ui_later.heightAnchor.constraint(greaterThanOrEqualToConstant: 48)
        ])
        updateActionsAxis()

        // Ordre de lecture logique : type + titre + méta, ⓘ, action principale, action secondaire.
        isAccessibilityElement = false
        accessibilityElements = [ui_content, ui_info_button, ui_primary, ui_later]
    }

    // MARK: Configure

    func configure(card: SuggestionCard) {
        // Badge de type + chip optionnel.
        ui_badge_stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        ui_badge_stack.addArrangedSubview(makeBadge(text: card.badgeKey.localized, color: card.type.badgeColor, filled: true))
        var chips = [String]()
        if card.isRemote { chips.append("suggestion_chip_remote".localized) }
        if let chip = card.chip, !chip.isEmpty { chips.append(chip) }
        for chip in chips {
            ui_badge_stack.addArrangedSubview(makeBadge(text: chip, color: UIColor(hexString: "#6D6C6C"), filled: false))
        }

        // Média : pour une personne, sa photo (entraide) sur ses initiales, qui restent le repli ;
        // sans nom ni photo, comme pour les autres types, une vignette emoji (repli par type).
        resetMediaPhoto()
        let photoURL = card.type == .action ? card.authorAvatarURL : nil
        if (card.type == .action || card.type == .connexion), card.mediaEmoji == nil,
           (card.authorName != nil || photoURL != nil) {
            ui_media.layer.cornerRadius = 26
            ui_media.backgroundColor = card.type.thumbBackground
            if let author = card.authorName {
                ui_media_label.font = ApplicationTheme.getFontNunitoBold(size: 16)
                ui_media_label.textColor = card.type.badgeColor
                ui_media_label.text = initials(of: author)
            } else {
                // Photo sans nom : l'emoji du type attend le chargement.
                ui_media_label.font = UIFont.systemFont(ofSize: 24)
                ui_media_label.text = card.type.fallbackEmoji
            }
            if let photoURL = photoURL { showMediaPhoto(photoURL) }
        } else {
            ui_media.layer.cornerRadius = 12
            ui_media.backgroundColor = card.type.thumbBackground
            ui_media_label.font = UIFont.systemFont(ofSize: 24)
            ui_media_label.text = card.mediaEmoji ?? card.type.fallbackEmoji
        }

        ui_author.text = card.authorName
        ui_author.isHidden = (card.authorName == nil) || card.type == .connexion
        ui_title.text = card.title
        ui_body.text = card.body
        ui_body.isHidden = (card.body ?? "").isEmpty

        // Méta : chaque ligne est optionnelle (pas de distance figée).
        ui_metas_stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for meta in card.metas {
            let label = UILabel()
            label.font = scaled(ApplicationTheme.getFontNunitoRegular(size: 13), style: .footnote)
            label.textColor = UIColor(hexString: "#6D6C6C")
            label.numberOfLines = 3
            label.adjustsFontForContentSizeCategory = true
            label.text = [meta.icon, meta.text].compactMap { $0 }.joined(separator: " ")
            ui_metas_stack.addArrangedSubview(label)
        }
        ui_metas_stack.isHidden = card.metas.isEmpty

        ui_primary.setTitle(card.cta.titleKey.localized, for: .normal)

        // Sans phrase du moteur à montrer, pas de bouton « ? » : il ouvrirait une feuille vide.
        let hasReasons = !SuggestionWhyViewController.displayedReasons(for: card).isEmpty
        ui_info_container.subviews.forEach { $0.isHidden = !hasReasons }
        accessibilityElements = hasReasons ? [ui_content, ui_info_button, ui_primary, ui_later] : [ui_content, ui_primary, ui_later]

        ui_content.accessibilityLabel = card.accessibilityReadout
    }

    /// Vrai quand la card n'a aucune phrase du moteur : le bouton « ? » est alors masqué.
    var isWhyButtonHidden: Bool { ui_info_button.isHidden }

    /// Réutilisation de la card (cellule de la home) : annule le chargement en cours et retire la photo,
    /// pour qu'elle ne reste pas sur la suggestion suivante.
    func prepareForReuse() {
        resetMediaPhoto()
    }

    private func resetMediaPhoto() {
        ui_media_image.sd_cancelCurrentImageLoad()
        ui_media_image.image = nil
        ui_media_image.isHidden = true
        ui_media_label.isHidden = false
        mediaPhotoURL = nil
    }

    /// Charge la photo avec SDWebImage (comme la liste des entraides de la home). Pendant le chargement et
    /// en cas d'échec, les initiales restent visibles, sans message d'erreur.
    private func showMediaPhoto(_ url: URL) {
        mediaPhotoURL = url
        ui_media_image.isHidden = false
        ui_media_image.sd_setImage(with: url, placeholderImage: nil, options: [], completed: { [weak self] image, _, _, _ in
            guard let self = self, image != nil, self.mediaPhotoURL == url else { return }
            self.ui_media_label.isHidden = true
        })
    }

    private func makeBadge(text: String, color: UIColor, filled: Bool) -> UIView {
        let label = UILabel()
        // Comme Android : badge en gras 12 (marges 11), puce en semi-gras 12 (marges 10).
        label.font = scaled(filled ? ApplicationTheme.getFontNunitoBold(size: 12) : ApplicationTheme.getFontNunitoSemiBold(size: 12), style: .caption1)
        label.adjustsFontForContentSizeCategory = true
        label.textColor = color
        label.text = text
        label.translatesAutoresizingMaskIntoConstraints = false

        let container = UIView()
        container.backgroundColor = filled ? .white : UIColor(white: 1, alpha: 0.6)
        container.layer.cornerRadius = 12
        container.addSubview(label)
        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: container.topAnchor, constant: 4),
            label.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -4),
            label.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: filled ? 11 : 10),
            label.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: filled ? -11 : -10)
        ])
        return container
    }

    private func initials(of name: String) -> String {
        let letters = name.split(separator: " ").prefix(2).compactMap { $0.first }
        return String(letters).uppercased()
    }

    // MARK: Layout

    override func didMoveToWindow() {
        super.didMoveToWindow()
        updateActionsAxis()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        updateActionsAxis()
    }

    /// Comme Android (échelle de police au-delà de 1,3) : en très grande taille de texte, les deux boutons s'empilent.
    private func updateActionsAxis() {
        ui_actions.axis = traitCollection.preferredContentSizeCategory >= .extraExtraExtraLarge ? .vertical : .horizontal
    }

    // MARK: Actions

    @objc private func infoTapped() { onInfoTapped?() }
    @objc private func primaryTapped() { onPrimaryTapped?() }
    @objc private func laterTapped() { onLaterTapped?() }
    @objc private func bodyTapped() { onBodyTapped?() }
}

/// Bouton en pilule (rayon = hauteur / 2), comme « Faire un don » : le rayon suit la hauteur réelle du bouton,
/// y compris quand il grandit avec la taille de texte.
final class PillButton: UIButton {
    override func layoutSubviews() {
        super.layoutSubviews()
        layer.cornerRadius = bounds.height / 2
    }
}
