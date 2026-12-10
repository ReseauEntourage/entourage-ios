//
//  HomeV2CellTitle.swift
//  entourage
//
//  Created by Clement entourage on 26/09/2023.
//

import Foundation
import UIKit

class HomeV2CellTitle:UITableViewCell{

    //OUTLET
    @IBOutlet weak var ui_label_title: UILabel!

    @IBOutlet weak var ui_label_subtitle: UILabel!
    @IBOutlet weak var height_subtitle: NSLayoutConstraint!
    //NOTE : if you want to reset the subtitle , just remove the height here and in xib
    //VARIABLE
    class var identifier: String {
        return String(describing: self)
    }

    /// Lien « Voir tout » à droite du titre (EN-9940), créé en code : il n'existe pas dans le xib.
    private let ui_button_see_all = UIButton(type: .system)
    private var titleTrailingWithoutAction: NSLayoutConstraint?
    private var titleTrailingWithAction: NSLayoutConstraint?
    private var onSeeAllTapped: (() -> Void)?

    override func awakeFromNib() {
        self.contentView.backgroundColor = UIColor(named: "white_orange_home")
        setupSeeAllButton()
    }

    private func setupSeeAllButton() {
        // Le titre a une marge fixe de 16 pt à droite dans le xib : on la remplace par deux contraintes,
        // l'une sans lien, l'autre qui laisse la place au lien.
        contentView.constraints
            .filter { ($0.firstItem === ui_label_title && $0.firstAttribute == .trailing)
                   || ($0.secondItem === ui_label_title && $0.secondAttribute == .trailing) }
            .forEach { $0.isActive = false }
        let withoutAction = ui_label_title.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16)
        let withAction = ui_label_title.trailingAnchor.constraint(lessThanOrEqualTo: ui_button_see_all.leadingAnchor, constant: -8)
        withoutAction.isActive = true
        titleTrailingWithoutAction = withoutAction
        titleTrailingWithAction = withAction

        ui_button_see_all.translatesAutoresizingMaskIntoConstraints = false
        ui_button_see_all.setTitleColor(.appOrange, for: .normal)
        ui_button_see_all.titleLabel?.font = UIFontMetrics(forTextStyle: .footnote).scaledFont(for: ApplicationTheme.getFontQuickSandBold(size: 14))
        ui_button_see_all.titleLabel?.adjustsFontForContentSizeCategory = true
        ui_button_see_all.setContentHuggingPriority(.required, for: .horizontal)
        ui_button_see_all.setContentCompressionResistancePriority(.required, for: .horizontal)
        ui_button_see_all.accessibilityIdentifier = "home_see_all_contents"
        ui_button_see_all.addTarget(self, action: #selector(seeAllTapped), for: .touchUpInside)
        ui_button_see_all.isHidden = true
        contentView.addSubview(ui_button_see_all)
        NSLayoutConstraint.activate([
            ui_button_see_all.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            ui_button_see_all.centerYAnchor.constraint(equalTo: ui_label_title.centerYAnchor),
            // Zone tactile d'au moins 44 pt.
            ui_button_see_all.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
            ui_button_see_all.widthAnchor.constraint(greaterThanOrEqualToConstant: 44)
        ])
    }

    /// `seeAllTitle` : sans lien, la cellule reste un simple titre.
    func configure(title:String, subtitle:String, seeAllTitle: String? = nil, onSeeAllTapped: (() -> Void)? = nil){
        self.ui_label_title.text = title
        self.ui_label_subtitle.text = subtitle
        self.onSeeAllTapped = onSeeAllTapped
        if let seeAllTitle = seeAllTitle {
            ui_button_see_all.setTitle(seeAllTitle, for: .normal)
            ui_button_see_all.isHidden = false
            titleTrailingWithoutAction?.isActive = false
            titleTrailingWithAction?.isActive = true
        } else {
            ui_button_see_all.isHidden = true
            titleTrailingWithAction?.isActive = false
            titleTrailingWithoutAction?.isActive = true
        }
    }

    @objc private func seeAllTapped() { onSeeAllTapped?() }
}
