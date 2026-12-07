//
//  EventDetailTopFullCell.swift
//  entourage
//
//  Created by Jerome on 08/07/2022.
//

import UIKit
import SDWebImage
import ActiveLabel
import MapKit
import SwiftUI

class EventDetailTopFullCell: UITableViewCell {
    
    @IBOutlet weak var ui_iv_date: UIImageView!
    @IBOutlet weak var ui_iv_time: UIImageView!
    @IBOutlet weak var ui_iv_place: UIImageView!
    @IBOutlet weak var ui_constraint_listview_top_margin: NSLayoutConstraint?
    @IBOutlet weak var ui_main_view: UIView!
    @IBOutlet weak var ui_title: UILabel!
    @IBOutlet weak var ui_lbl_nb_members: UILabel!
    @IBOutlet weak var ui_img_member_1: UIImageView!
    @IBOutlet weak var ui_img_member_2: UIImageView!
    @IBOutlet weak var ui_img_member_3: UIImageView!
    @IBOutlet weak var ui_lbl_about_title: UILabel?
    @IBOutlet weak var ui_lbl_about_desc: ActiveLabel?
    @IBOutlet weak var ui_taglist_view: TagListView?
    @IBOutlet weak var ui_start_time: UILabel!
    @IBOutlet weak var ui_start_date: UILabel!
    @IBOutlet weak var ui_view_place_limit: UIView!
    @IBOutlet weak var ui_place_limit_nb: UILabel!
    @IBOutlet weak var adress_view_top_constraint: NSLayoutConstraint!
    @IBOutlet weak var ui_iv_location: UIImageView!
    @IBOutlet weak var ui_location_name: UILabel!
    @IBOutlet weak var ui_label_organised_by: UILabel!
    @IBOutlet weak var ui_view_organised_by: UIView!
    @IBOutlet weak var ui_view_association: UIView!
    @IBOutlet weak var ui_label_association: UILabel!
    @IBOutlet weak var ui_button_go_to_discussion: UIButton!
    @IBOutlet weak var ui_view_discussion_box: UIView!
    @IBOutlet weak var ui_constraint_discussion_box_top: NSLayoutConstraint!
    @IBOutlet weak var ui_constraint_discussion_box_bottom: NSLayoutConstraint!
    @IBOutlet weak var ui_constraint_discussion_box_height: NSLayoutConstraint!
    @IBOutlet weak var ui_label_discussion_title: UILabel!
    @IBOutlet weak var ui_label_discussion_desc: UILabel!
    
    
    @IBOutlet weak var ui_view_reserved_female: UIView!
    @IBOutlet weak var ui_constraint_height_reserved_female: NSLayoutConstraint!
    @IBOutlet weak var ui_lbl_reserved_female: UILabel?

    // Zone de statut d'inscription (EN-9897), sous les infos de l'événement : bandeau « Vous êtes inscrit·e »
    // ou toast « inscription annulée », rendus en SwiftUI (EventRegistrationStatusView) dans ce conteneur pleine largeur.
    @IBOutlet weak var ui_view_registration_container: UIView!
    @IBOutlet weak var ui_constraint_registration_banner_top: NSLayoutConstraint!

    @IBOutlet weak var ui_mapview: MKMapView!
    @IBOutlet weak var ui_height_map_view: NSLayoutConstraint!

    weak var delegate: EventDetailTopCellDelegate? = nil
    
    let topMarginConstraint: CGFloat = 24
    let cornerRadiusTag: CGFloat = 15
    let regionRadius: CLLocationDistance = 500
    let mapHeight: CGFloat = 180

    class var identifier: String { return String(describing: self) }
    
    override func awakeFromNib() {
        super.awakeFromNib()
        
        ui_main_view.layer.cornerRadius = ApplicationTheme.bigCornerRadius
        
        ui_title.setupFontAndColor(style: ApplicationTheme.getFontH1Noir())
        ui_lbl_nb_members.setFontBody(size: 15)
        ui_lbl_about_title?.setupFontAndColor(style: ApplicationTheme.getFontH2Noir())
        ui_lbl_about_title?.text = "event_detail_about_title".localized
        ui_lbl_about_desc?.setupFontAndColor(style: ApplicationTheme.getFontCourantRegularNoir())
        ui_lbl_about_desc?.enableLongPressCopy()
        
        ui_taglist_view?.backgroundColor = .appBeigeClair
        ui_taglist_view?.tagBackgroundColor = ApplicationTheme.getFontCategoryBubble().color
        ui_taglist_view?.cornerRadius = cornerRadiusTag
        ui_taglist_view?.textFont = ApplicationTheme.getFontCategoryBubble().font
        ui_taglist_view?.textColor = .appOrange
        ui_taglist_view?.alignment = .left
        
        // Values to align and padding tags
        ui_taglist_view?.marginY = 12
        ui_taglist_view?.marginX = 12
        ui_taglist_view?.paddingX = 15
        ui_taglist_view?.paddingY = 9
        
        ui_img_member_1.layer.cornerRadius = ui_img_member_1.frame.height / 2
        ui_img_member_2.layer.cornerRadius = ui_img_member_2.frame.height / 2
        ui_img_member_3.layer.cornerRadius = ui_img_member_3.frame.height / 2
        
        ui_view_reserved_female.layer.cornerRadius = 12
        ui_view_reserved_female.backgroundColor = UIColor.appViolet
        ui_lbl_reserved_female?.text = "event_detail_reserved_female_label".localized
        ui_lbl_reserved_female?.setFontTitle(size: 13)

        ui_view_place_limit.isHidden = true

        setupRegistrationHost()

        self.ui_view_discussion_box.layer.cornerRadius = 20
        self.ui_view_discussion_box.layer.borderWidth = 1.0
        self.ui_view_discussion_box.layer.borderColor = UIColor.appOrange.cgColor
        self.ui_label_discussion_title.text = "event_discussion_title".localized
        self.ui_label_discussion_title.font = ApplicationTheme.getFontQuickSandBold(size: 14)
        self.ui_label_discussion_desc.text = "event_discussion_desc".localized
        self.ui_label_discussion_desc.numberOfLines = 0

        ui_mapview.delegate = self
        ui_mapview.layer.cornerRadius = 20
    }
    
    // MARK: - Statut d'inscription (SwiftUI) -

    private var registrationHost: UIHostingController<EventRegistrationStatusView>?

    /// Intègre la vue SwiftUI dans le conteneur du xib, collée aux quatre bords : la hauteur du conteneur
    /// (donc du bandeau) vient de la taille intrinsèque de la vue SwiftUI.
    private func setupRegistrationHost() {
        let host = UIHostingController(rootView: makeRegistrationView(status: .hidden))
        host.view.translatesAutoresizingMaskIntoConstraints = false
        host.view.backgroundColor = .clear
        host.view.setContentHuggingPriority(.required, for: .vertical)
        host.view.setContentCompressionResistancePriority(.required, for: .vertical)
        ui_view_registration_container.addSubview(host.view)
        NSLayoutConstraint.activate([
            host.view.topAnchor.constraint(equalTo: ui_view_registration_container.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: ui_view_registration_container.bottomAnchor),
            host.view.leadingAnchor.constraint(equalTo: ui_view_registration_container.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: ui_view_registration_container.trailingAnchor)
        ])
        registrationHost = host
    }

    private func makeRegistrationView(status: EventRegistrationStatus) -> EventRegistrationStatusView {
        EventRegistrationStatusView(status: status,
                                    onUnregister: { [weak self] in self?.delegate?.unregister() },
                                    onDismissToast: { [weak self] in self?.delegate?.dismissUnregisterToast() })
    }

    /// Affiche le bandeau, le toast ou rien. Le conteneur se replie de lui-même (UIStackView) quand il est masqué.
    func setRegistrationStatus(_ status: EventRegistrationStatus) {
        registrationHost?.rootView = makeRegistrationView(status: status)
        registrationHost?.view.invalidateIntrinsicContentSize()
        ui_view_registration_container.isHidden = (status == .hidden)
        // 14 pt entre le bloc d'infos et le bandeau / le toast.
        ui_constraint_registration_banner_top.constant = (status == .hidden) ? 0 : 14
    }

    private var lastTagListWidth: CGFloat = 0
    
    override func layoutSubviews() {
        super.layoutSubviews()
        // Largeur définitive connue : on refait la répartition des tags en lignes pour qu'aucun ne déborde à droite.
        guard let tagList = ui_taglist_view, tagList.bounds.width != lastTagListWidth else { return }
        lastTagListWidth = tagList.bounds.width
        tagList.setNeedsLayout()
        tagList.invalidateIntrinsicContentSize()
        DispatchQueue.main.async { [weak self] in
            self?.superview?.setNeedsLayout()
            (self?.superview as? UITableView)?.beginUpdates()
            (self?.superview as? UITableView)?.endUpdates()
        }
    }
    
    @objc func onParticipateClick() {
        delegate?.joinLeave()
    }
    
    func populateCell(event: Event?, delegate: EventDetailTopCellDelegate, isEntourageEvent: Bool, showsUnregisterToast: Bool = false) {
        
        self.delegate = delegate
        let isMember = event?.isMember ?? false
        // L'organisateur n'a pas de désinscription (son bouton est « Annuler l'événement ») : pas de bandeau.
        let isOrganizer = event?.author?.uid == UserDefaults.currentUser?.sid
        let showsRegistrationBanner = isMember && !isOrganizer
        // Le toast « inscription annulée » prend la place du bandeau, tant que l'utilisateur n'est pas ré-inscrit.
        if showsRegistrationBanner {
            setRegistrationStatus(.registered)
        } else if showsUnregisterToast && !isMember {
            setRegistrationStatus(.cancelled)
        } else {
            setRegistrationStatus(.hidden)
        }
        if isMember {
            self.ui_view_discussion_box.isHidden = false
            self.ui_constraint_discussion_box_top?.constant = 20
            self.ui_constraint_discussion_box_bottom?.constant = 20
            self.ui_constraint_discussion_box_height?.constant = 74
        }else{
            self.ui_view_discussion_box.isHidden = true
            self.ui_constraint_discussion_box_top?.constant = 0
            self.ui_constraint_discussion_box_bottom?.constant = 0
            self.ui_constraint_discussion_box_height?.constant = 0
        }
        
        ui_img_member_1.isHidden = true
        ui_img_member_2.isHidden = true
        ui_img_member_3.isHidden = true
        ui_img_member_1.image = nil
        ui_img_member_2.image = nil
        ui_img_member_3.image = nil
        
        guard let event = event else {
            return
        }
        
        // --- GESTION DES MEMBRES / AVATARS ---
        if let _members = event.members {
            for i in 0..<_members.count {
                if i > 2 { break }
                switch i {
                case 0:
                    ui_img_member_1.isHidden = false
                    updateImageUrl(image: ui_img_member_1, imageUrl: _members[i].imageUrl)
                case 1:
                    ui_img_member_2.isHidden = false
                    updateImageUrl(image: ui_img_member_2, imageUrl: _members[i].imageUrl)
                case 2:
                    ui_img_member_3.isHidden = false
                    updateImageUrl(image: ui_img_member_3, imageUrl: _members[i].imageUrl)
                default:
                    break
                }
            }
        }
        
        let _membersCount: Int = event.membersCount ?? 0

        ui_lbl_nb_members.text = ""
        var membersCount = ""
        if _membersCount > 1 {
            membersCount = String(format: "event_members_cell_list".localized, _membersCount)
        } else {
            membersCount = String(format: "event_member_cell_list".localized, _membersCount)
        }
        ui_lbl_nb_members.text = membersCount
        
        // --- TITRE et DESCRIPTION ---
        ui_title.text = event.title
        ui_title.textColor = event.isCanceled() ? .appGris112 : .black
        if let _desc = event.descriptionEvent {
            ui_lbl_about_desc?.text = _desc
            ui_lbl_about_desc?.handleURLTap({ url in
                delegate.showWebUrl(url: url)
            })
        }
        
        if let reservedFemale = event.metadata?.reservedFemale, reservedFemale {
            ui_view_reserved_female.isHidden = false
            ui_constraint_height_reserved_female.constant = 26
        } else {
            ui_view_reserved_female.isHidden = true
            ui_constraint_height_reserved_female.constant = 0
        }

        // --- PLACES LIMIT ---
        if let placeLimit = event.metadata?.place_limit, placeLimit > 0 {
            ui_view_place_limit.isHidden = false
            ui_place_limit_nb.text = String(format: "event_places_detail".localized, placeLimit)
        } else {
            ui_view_place_limit.isHidden = true
        }
        
        // --- DATES & HEURE ---
        ui_start_date.text = event.startDateNameFormatted
        ui_start_time.text = event.startTimeFormatted
        
        // --- ADRESSE / ONLINE ---
        var _addressName = ""
        if event.isOnline ?? false {
            _addressName = event.onlineEventUrl ?? "-"
            ui_iv_location.image = event.isCanceled() ? UIImage(named: "ic_web_grey") : UIImage(named: "ic_web")
        } else {
            _addressName = event.addressName ?? "-"
            ui_iv_location.image = event.isCanceled() ? UIImage(named: "ic_location_grey") : UIImage(named: "ic_location")
        }
        
        if event.isCanceled() {
            ui_location_name.text = _addressName
        } else {
            // Si ce n’est pas annulé, on met un texte souligné cliquable (action showPlace)
            ui_location_name.attributedText = Utils.formatStringUnderline(textString: _addressName, textColor: .black)
        }
        
        configureMap(event: event)

        // --- ORGA + ASSO ---
        if let _author = event.author {
            ui_label_organised_by.text = "event_top_cell_organised_by".localized + _author.displayName
            ui_view_organised_by.isHidden = false
            if let _asso = _author.partner {
                ui_view_association.isHidden = false
                ui_label_association.text = String(format: "event_top_cell_asso".localized, _asso.name)
            } else {
                ui_view_association.isHidden = true
            }
        } else {
            ui_view_organised_by.isHidden = true
            ui_view_association.isHidden = true
        }
        
        if isEntourageEvent {
            ui_label_association.text = String(format: "event_top_cell_asso".localized, "Entourage")
            ui_view_association.isHidden = false
        }
        
        // --- TAGS / INTERETS ---
        ui_taglist_view?.removeAllTags()
        let extraTags = event.accessibilityTagTitles
        for tag in extraTags {
            ui_taglist_view?.addTag(tag)
        }
        if let _interests = event.interests {
            for interest in _interests {
                if let tagName = Metadatas.sharedInstance.tagsInterest?.getTagNameFrom(key: interest) {
                    ui_taglist_view?.addTag(tagName)
                } else {
                    ui_taglist_view?.addTag(interest)
                }
            }
            
            ui_constraint_listview_top_margin?.constant = (_interests.isEmpty && extraTags.isEmpty) ? 0 : topMarginConstraint
        } else {
            ui_constraint_listview_top_margin?.constant = topMarginConstraint
        }
        // Les tags sont répartis en lignes selon la largeur de la vue : on la recalcule une fois la cellule dimensionnée.
        contentView.layoutIfNeeded()
        ui_taglist_view?.setNeedsLayout()
        ui_taglist_view?.layoutIfNeeded()
        ui_taglist_view?.invalidateIntrinsicContentSize()
        
        // Désactive éventuellement le bouton si l’événement est annulé ou passé
        self.disableButtonIfCancelOrPast(event: event)
        
        // Ajuste la contrainte pour l’adresse
        adjustConstraintForLabel(label: ui_location_name, constraint: adress_view_top_constraint)
    }

    
    private func configureMap(event: Event) {
        ui_mapview.removeAnnotations(ui_mapview.annotations)

        guard !(event.isOnline ?? true),
              let lat = event.location?.latitude,
              let lon = event.location?.longitude,
              !(lat == 0 && lon == 0) else {
            ui_mapview.isHidden = true
            ui_height_map_view.constant = 0
            return
        }

        ui_mapview.isHidden = false
        ui_height_map_view.constant = mapHeight
        let coordinate = CLLocationCoordinate2D(latitude: lat, longitude: lon)
        ui_mapview.addAnnotation(PoiAnnot(title: "", coordinate: coordinate))
        ui_mapview.setRegion(MKCoordinateRegion(center: coordinate,
                                                latitudinalMeters: regionRadius,
                                                longitudinalMeters: regionRadius),
                             animated: false)
    }

    private func adjustConstraintForLabel(label: UILabel, constraint: NSLayoutConstraint) {
        let text = label.text ?? ""
        let font = label.font ?? UIFont.systemFont(ofSize: 17)
        
        let maxSize = CGSize(width: label.frame.width, height: CGFloat.greatestFiniteMagnitude)
        let textBoundingRect = NSString(string: text).boundingRect(
            with: maxSize,
            options: .usesLineFragmentOrigin,
            attributes: [.font: font],
            context: nil
        )
        
        let singleLineHeight = "Test".size(withAttributes: [.font: font]).height
        
        if textBoundingRect.height > singleLineHeight {
            // Text occupies more than one line
            constraint.constant = 40
        } else {
            // Text occupies only one line
            constraint.constant = 20
        }
    }
    
    private func disableButtonIfCancelOrPast(event: Event) {
        if event.checkIsEventPassed() {
            //TODO: Gérer éventuellement si l'événement est passé
            // Ex: désactiver le bouton "Participer"
        }
    }
    
    private func updateImageUrl(image: UIImageView, imageUrl: String?) {
        if let imageUrl = imageUrl, !imageUrl.isEmpty, let mainUrl = URL(string: imageUrl) {
            image.sd_setImage(with: mainUrl, placeholderImage: nil) { _image, error, _, _ in
                if error != nil {
                    image.image = UIImage(named: "placeholder_user")
                }
            }
        }
        else {
            image.image = UIImage(named: "placeholder_user")
        }
    }
    
    @IBAction func action_show_user(_ sender: Any) {
        // Optionnel : si vous voulez montrer l’organisateur
    }
    
    @IBAction func action_show_members(_ sender: Any) {
        delegate?.showMembers()
    }
    
    @IBAction func action_show_place(_ sender: Any) {
        delegate?.showPlace()
    }

    @IBAction func action_go_to_discussion(_ sender: Any) {
        delegate?.showDiscussion()
    }

}

// MARK: - MKMapViewDelegate -
extension EventDetailTopFullCell: MKMapViewDelegate {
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

// MARK: - Protocol -
protocol EventDetailTopCellDelegate: AnyObject {
    func showMembers()
    func joinLeave()
    func showDetailFull()
    func showDiscussion()
    func showPlace()
    func showWebUrl(url: URL)
    func showUser()
    func share()
    func showAgenda()
    func unregister()
    func dismissUnregisterToast()
}

