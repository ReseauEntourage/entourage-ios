import UIKit

/// Fenêtre de félicitations affichée une seule fois par utilisateur, quand les 4 étapes du parcours de bienvenue
/// sont franchies (faites ou passées). Carte centrée par-dessus l'accueil assombri, photo en haut, confettis.
class WelcomeJourneyCelebrationPopupViewController: UIViewController {

    private let containerView = UIView()
    private let photoView = UIImageView()
    private let closeButton = UIButton(type: .custom)
    private let titleLabel = UILabel()
    private let descriptionLabel = UILabel()
    private let ctaButton = UIButton(type: .custom)
    private var confettiLayer: CAEmitterLayer?

    var onDismiss: (() -> Void)?

    override func viewDidLoad() {
        super.viewDidLoad()
        setupView()
        setupConstraints()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        startConfettiIfAllowed()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        ctaButton.layer.cornerRadius = ctaButton.bounds.height / 2
        confettiLayer?.frame = view.bounds
        confettiLayer?.emitterPosition = CGPoint(x: view.bounds.midX, y: -10)
        confettiLayer?.emitterSize = CGSize(width: view.bounds.width, height: 1)
    }

    private func setupView() {
        view.backgroundColor = UIColor.black.withAlphaComponent(0.6)

        containerView.backgroundColor = .white
        containerView.layer.cornerRadius = 24
        containerView.clipsToBounds = true
        containerView.translatesAutoresizingMaskIntoConstraints = false
        containerView.accessibilityViewIsModal = true
        view.addSubview(containerView)

        // Photo : bénévoles qui célèbrent, cadrée sur les visages (la photo d'origine est un plan large).
        photoView.image = UIImage(named: "event_sheet_welcome")
        photoView.contentMode = .scaleToFill
        photoView.layer.contentsRect = CGRect(x: 0.1, y: 0.25, width: 0.85, height: 0.53)
        photoView.clipsToBounds = true
        photoView.isAccessibilityElement = true
        photoView.accessibilityLabel = "home_v2_welcome_celebration_photo_desc".localized
        photoView.accessibilityIdentifier = "welcome_celebration_photo"
        photoView.translatesAutoresizingMaskIntoConstraints = false
        containerView.addSubview(photoView)

        closeButton.setImage(UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .bold)), for: .normal)
        closeButton.tintColor = UIColor.appGreyishBrown
        closeButton.backgroundColor = UIColor.white.withAlphaComponent(0.92)
        closeButton.layer.cornerRadius = 18
        closeButton.accessibilityLabel = "close".localized
        closeButton.accessibilityIdentifier = "welcome_celebration_close"
        closeButton.addTarget(self, action: #selector(onCloseTap), for: .touchUpInside)
        closeButton.translatesAutoresizingMaskIntoConstraints = false
        containerView.addSubview(closeButton)

        titleLabel.text = "home_v2_welcome_celebration_title".localized
        titleLabel.setFontTitle(size: 22)
        titleLabel.textColor = UIColor.appOrange
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 0
        titleLabel.accessibilityTraits = .header
        titleLabel.accessibilityIdentifier = "welcome_celebration_title"
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        containerView.addSubview(titleLabel)

        descriptionLabel.text = "home_v2_welcome_celebration_desc".localized
        descriptionLabel.setFontBody(size: 15)
        descriptionLabel.textColor = UIColor.appGreyishBrown
        descriptionLabel.textAlignment = .center
        descriptionLabel.numberOfLines = 0
        descriptionLabel.translatesAutoresizingMaskIntoConstraints = false
        containerView.addSubview(descriptionLabel)

        ctaButton.setTitle("home_v2_welcome_celebration_btn".localized, for: .normal)
        ctaButton.titleLabel?.font = UIFont(name: "Quicksand-Bold", size: 16) ?? .boldSystemFont(ofSize: 16)
        ctaButton.setTitleColor(.white, for: .normal)
        ctaButton.backgroundColor = UIColor.appOrange
        ctaButton.accessibilityIdentifier = "welcome_celebration_cta"
        ctaButton.addTarget(self, action: #selector(onCtaTap), for: .touchUpInside)
        ctaButton.translatesAutoresizingMaskIntoConstraints = false
        containerView.addSubview(ctaButton)
    }

    private func setupConstraints() {
        NSLayoutConstraint.activate([
            containerView.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            containerView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 32),
            containerView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -32),

            photoView.topAnchor.constraint(equalTo: containerView.topAnchor),
            photoView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
            photoView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
            photoView.heightAnchor.constraint(equalTo: photoView.widthAnchor, multiplier: 0.58),

            closeButton.topAnchor.constraint(equalTo: containerView.topAnchor, constant: 12),
            closeButton.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -12),
            closeButton.widthAnchor.constraint(equalToConstant: 36),
            closeButton.heightAnchor.constraint(equalToConstant: 36),

            titleLabel.topAnchor.constraint(equalTo: photoView.bottomAnchor, constant: 24),
            titleLabel.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 24),
            titleLabel.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -24),

            descriptionLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 12),
            descriptionLabel.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 24),
            descriptionLabel.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -24),

            ctaButton.topAnchor.constraint(equalTo: descriptionLabel.bottomAnchor, constant: 24),
            ctaButton.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 24),
            ctaButton.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -24),
            ctaButton.heightAnchor.constraint(equalToConstant: 50),
            ctaButton.bottomAnchor.constraint(equalTo: containerView.bottomAnchor, constant: -24)
        ])
    }

    // MARK: - Confettis

    /// Nombre de passages de confettis, durée d'émission d'un passage et délai entre deux départs (en secondes).
    private static let confettiPasses = 3
    private static let confettiPassDuration = 1.0
    private static let confettiPassInterval = 2.5

    private var reduceMotion: Bool {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-UITestReduceMotion") { return true }
        #endif
        return UIAccessibility.isReduceMotionEnabled
    }

    /// Confettis qui tombent par-dessus l'écran à l'ouverture. Aucune animation si « Réduire les animations » est actif.
    private func startConfettiIfAllowed() {
        #if DEBUG
        addUITestMarker()
        #endif
        guard !reduceMotion, confettiLayer == nil else { return }
        let colors: [UIColor] = [UIColor.appOrange, .systemYellow, .systemGreen, .systemPink, .systemBlue]
        let emitter = CAEmitterLayer()
        emitter.emitterShape = .line
        emitter.frame = view.bounds
        emitter.emitterPosition = CGPoint(x: view.bounds.midX, y: -10)
        emitter.emitterSize = CGSize(width: view.bounds.width, height: 1)
        emitter.emitterCells = colors.map { color in
            let cell = CAEmitterCell()
            cell.contents = Self.confettiImage(color: color).cgImage
            cell.birthRate = 5
            cell.lifetime = 4
            cell.velocity = 220
            cell.velocityRange = 80
            cell.emissionLongitude = .pi
            cell.emissionRange = .pi / 5
            cell.spin = 3
            cell.spinRange = 4
            cell.scale = 0.6
            cell.scaleRange = 0.3
            cell.yAcceleration = 120
            return cell
        }
        view.layer.addSublayer(emitter)
        confettiLayer = emitter
        // Trois passages de confettis, séparés par une pause, puis la pluie s'arrête pour laisser lire le texte.
        emitter.birthRate = 0
        for pass in 0..<Self.confettiPasses {
            let start = Double(pass) * Self.confettiPassInterval
            DispatchQueue.main.asyncAfter(deadline: .now() + start) { [weak emitter] in
                emitter?.birthRate = 1
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + start + Self.confettiPassDuration) { [weak emitter] in
                emitter?.birthRate = 0
            }
        }
    }

    #if DEBUG
    /// Repère invisible pour les tests UI : indique si les confettis sont lancés (« confetti ») ou non (« still »).
    private func addUITestMarker() {
        let marker = UIView(frame: CGRect(x: 0, y: 0, width: 1, height: 1))
        marker.isAccessibilityElement = true
        marker.accessibilityIdentifier = "welcome_celebration_confetti"
        marker.accessibilityValue = reduceMotion ? "still" : "confetti"
        view.addSubview(marker)
    }
    #endif

    private static func confettiImage(color: UIColor) -> UIImage {
        let size = CGSize(width: 10, height: 6)
        return UIGraphicsImageRenderer(size: size).image { _ in
            color.setFill()
            UIBezierPath(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 1).fill()
        }
    }

    // MARK: - Fermeture

    @objc private func onCtaTap() { close() }
    @objc private func onCloseTap() { close() }

    private func close() {
        confettiLayer?.removeFromSuperlayer()
        confettiLayer = nil
        dismiss(animated: true) { [weak self] in
            self?.onDismiss?()
        }
    }
}
