//
//  EventDetailComponents.swift
//  entourage
//
//  Briques SwiftUI de la page d'un événement (change improve-event-journey) qui n'ont pas
//  d'équivalent natif en iOS 14 : image distante, texte avec liens, carte, étiquettes sur plusieurs
//  lignes et pull-to-refresh.
//

import SwiftUI
import UIKit
import MapKit
import SDWebImage

// MARK: - Couleurs et polices de la maquette -

enum EventDetailStyle {
    static let orange = Color(UIColor.appOrange)                       // #FF9739
    static let orangeDark = Color(UIColor(hexString: "#F55F24"))
    static let ink = Color(UIColor(hexString: "#222222"))
    static let muted = Color(UIColor(hexString: "#6A6A6A"))
    static let faint = Color(UIColor(hexString: "#9A9A9A"))
    static let softBackground = Color(UIColor(hexString: "#FEF5EB"))   // beige-clair2
    static let tagBackground = Color(UIColor(hexString: "#FEF5EB"))
    static let separator = Color(UIColor(hexString: "#F3F0EC"))
    static let mapBackground = Color(UIColor(hexString: "#F7F5F3"))
    static let mapBorder = Color(UIColor(hexString: "#EBEBEB"))
    static let roundButtonBorder = Color(UIColor(hexString: "#DDDDDD"))
    static let disabledButton = Color(UIColor.appGris112)

    static func quicksandBold(_ size: CGFloat) -> Font { Font(ApplicationTheme.getFontQuickSandBold(size: size)) }
    static func nunito(_ size: CGFloat) -> Font { Font(ApplicationTheme.getFontNunitoRegular(size: size)) }
    static func nunitoSemiBold(_ size: CGFloat) -> Font { Font(ApplicationTheme.getFontNunitoSemiBold(size: size)) }
    static func nunitoBold(_ size: CGFloat) -> Font { Font(ApplicationTheme.getFontNunitoBold(size: size)) }
}

extension Color {
    /// Couleur à partir d'un hexadécimal de la maquette (`#RRGGBB`).
    init(eventHex: String) { self.init(UIColor(hexString: eventHex)) }
}

// MARK: - Image distante -

/// Image de couverture (SDWebImage) avec repli sur l'image par défaut des événements.
struct EventCoverImageView: UIViewRepresentable {
    let url: URL?
    let placeholderName: String

    func makeUIView(context: Context) -> UIImageView {
        let imageView = UIImageView()
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.setContentHuggingPriority(.defaultLow, for: .horizontal)
        imageView.setContentHuggingPriority(.defaultLow, for: .vertical)
        imageView.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        imageView.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        return imageView
    }

    func updateUIView(_ uiView: UIImageView, context: Context) {
        let placeholder = UIImage(named: placeholderName)
        guard let url = url else {
            uiView.image = placeholder
            return
        }
        uiView.sd_setImage(with: url, placeholderImage: nil) { _, error, _, _ in
            if error != nil { uiView.image = placeholder }
        }
    }
}

// MARK: - Texte avec liens -

private final class IntrinsicTextView: UITextView {
    private var lastWidth: CGFloat = 0

    override var intrinsicContentSize: CGSize {
        let width = bounds.width > 0 ? bounds.width : UIScreen.main.bounds.width - 40
        let size = sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        return CGSize(width: UIView.noIntrinsicMetric, height: ceil(size.height))
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if bounds.width != lastWidth {
            lastWidth = bounds.width
            invalidateIntrinsicContentSize()
        }
    }
}

/// Description d'un événement : liens cliquables (ouverts par l'hôte), texte sélectionnable.
struct EventLinkedTextView: UIViewRepresentable {
    let text: String
    let onOpenURL: (URL) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onOpenURL: onOpenURL) }

    func makeUIView(context: Context) -> UITextView {
        let view = IntrinsicTextView()
        view.isEditable = false
        view.isScrollEnabled = false
        view.backgroundColor = .clear
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.dataDetectorTypes = .link
        view.linkTextAttributes = [.foregroundColor: UIColor.appOrange, .underlineStyle: NSUnderlineStyle.single.rawValue]
        view.delegate = context.coordinator
        view.setContentHuggingPriority(.required, for: .vertical)
        view.setContentCompressionResistancePriority(.required, for: .vertical)
        return view
    }

    func updateUIView(_ uiView: UITextView, context: Context) {
        context.coordinator.onOpenURL = onOpenURL
        let style = NSMutableParagraphStyle()
        style.minimumLineHeight = 22
        style.maximumLineHeight = 22
        uiView.attributedText = NSAttributedString(string: text, attributes: [
            .font: ApplicationTheme.getFontNunitoRegular(size: 15),
            .foregroundColor: UIColor(hexString: "#222222"),
            .paragraphStyle: style
        ])
        uiView.invalidateIntrinsicContentSize()
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var onOpenURL: (URL) -> Void
        init(onOpenURL: @escaping (URL) -> Void) { self.onOpenURL = onOpenURL }

        func textView(_ textView: UITextView, shouldInteractWith URL: URL, in characterRange: NSRange,
                      interaction: UITextItemInteraction) -> Bool {
            onOpenURL(URL)
            return false
        }
    }
}

// MARK: - Carte -

/// Carte du lieu : un repère, non interactive (un toucher ouvre Plans via l'hôte).
struct EventMapView: UIViewRepresentable {
    let latitude: Double
    let longitude: Double

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.delegate = context.coordinator
        map.isUserInteractionEnabled = false
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        let coordinate = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        map.removeAnnotations(map.annotations)
        map.addAnnotation(PoiAnnot(title: "", coordinate: coordinate))
        map.setRegion(MKCoordinateRegion(center: coordinate, latitudinalMeters: 500, longitudinalMeters: 500), animated: false)
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            guard annotation is PoiAnnot else { return nil }
            let identifier = "pin"
            let view = mapView.dequeueReusableAnnotationView(withIdentifier: identifier)
                ?? MKAnnotationView(annotation: annotation, reuseIdentifier: identifier)
            view.annotation = annotation
            view.canShowCallout = false
            view.image = UIImage(named: "ic_poi_event_map")
            return view
        }
    }
}

// MARK: - Étiquettes sur plusieurs lignes -

/// Passe à la ligne quand une étiquette ne tient plus (pas de `Layout` en iOS 14).
struct EventWrappingTags: View {
    let tags: [String]
    @State private var totalHeight: CGFloat = 0

    var body: some View {
        GeometryReader { proxy in
            generate(in: proxy)
        }
        .frame(height: totalHeight)
    }

    private func generate(in proxy: GeometryProxy) -> some View {
        var x: CGFloat = 0
        var y: CGFloat = 0
        return ZStack(alignment: .topLeading) {
            ForEach(tags, id: \.self) { tag in
                tagView(tag)
                    .padding(.trailing, 8)
                    .padding(.bottom, 8)
                    .alignmentGuide(.leading) { dimension in
                        if abs(x - dimension.width) > proxy.size.width {
                            x = 0
                            y -= dimension.height
                        }
                        let result = x
                        if tag == tags.last { x = 0 } else { x -= dimension.width }
                        return result
                    }
                    .alignmentGuide(.top) { _ in
                        let result = y
                        if tag == tags.last { y = 0 }
                        return result
                    }
            }
        }
        .background(HeightReader(height: $totalHeight))
    }

    private func tagView(_ tag: String) -> some View {
        Text(tag)
            .font(EventDetailStyle.nunitoSemiBold(13))
            .foregroundColor(EventDetailStyle.orangeDark)
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
            .background(Capsule().fill(EventDetailStyle.tagBackground))
    }
}

private struct HeightReader: View {
    @Binding var height: CGFloat

    var body: some View {
        GeometryReader { proxy -> Color in
            DispatchQueue.main.async { height = proxy.size.height }
            return Color.clear
        }
    }
}

// MARK: - Pull-to-refresh -

/// Ajoute un `UIRefreshControl` au `UIScrollView` qui contient cette vue (le `refreshable` de SwiftUI est iOS 15).
struct EventPullToRefresh: UIViewRepresentable {
    let onRefresh: () -> Void
    /// Appelé avec le décalage de défilement par rapport à la position d'ouverture (0 en haut de page).
    var onScroll: (CGFloat) -> Void = { _ in }

    func makeCoordinator() -> Coordinator { Coordinator(onRefresh: onRefresh) }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.onRefresh = onRefresh
        context.coordinator.onScroll = onScroll
        DispatchQueue.main.async {
            guard let scrollView = Self.enclosingScrollView(of: uiView) else { return }
            context.coordinator.observe(scrollView)
            guard scrollView.refreshControl == nil else { return }
            let control = UIRefreshControl()
            control.tintColor = .appOrange
            control.addTarget(context.coordinator, action: #selector(Coordinator.refresh(_:)), for: .valueChanged)
            scrollView.refreshControl = control
        }
    }

    private static func enclosingScrollView(of view: UIView) -> UIScrollView? {
        var current = view.superview
        while let candidate = current {
            if let scrollView = candidate as? UIScrollView { return scrollView }
            current = candidate.superview
        }
        return nil
    }

    final class Coordinator: NSObject {
        var onRefresh: () -> Void
        var onScroll: (CGFloat) -> Void = { _ in }
        private var observation: NSKeyValueObservation?
        private weak var observedScrollView: UIScrollView?
        private var baseline: CGFloat?

        init(onRefresh: @escaping () -> Void) { self.onRefresh = onRefresh }

        func observe(_ scrollView: UIScrollView) {
            guard observedScrollView !== scrollView else { return }
            observedScrollView = scrollView
            baseline = scrollView.contentOffset.y
            observation = scrollView.observe(\.contentOffset, options: [.new]) { [weak self] view, _ in
                guard let self = self else { return }
                // Le premier décalage mesuré (page ouverte, en haut) sert de référence.
                if self.baseline == nil { self.baseline = view.contentOffset.y }
                self.onScroll(view.contentOffset.y - (self.baseline ?? 0))
            }
        }

        @objc func refresh(_ sender: UIRefreshControl) {
            onRefresh()
            // Le rechargement a son propre indicateur (SVProgressHUD) : on rend la main tout de suite.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { sender.endRefreshing() }
        }
    }
}
