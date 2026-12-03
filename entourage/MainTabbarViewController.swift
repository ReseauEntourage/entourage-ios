//
//  OTMainTabbarViewController.swift
//  entourage
//
//  Created by Jr on 06/07/2020.
//  Copyright © 2020 Entourage. All rights reserved.
//

import UIKit

/// Ordre des onglets de la barre : sert à la fois d'index (`selectedIndex`) et de tag (`UITabBarItem.tag`).
enum MainTab: Int {
    case home = 0, actions, events, messages, groups
}

class MainTabbarViewController: UITabBarController {

    var homeVC: UINavigationController!
    var actionsVC: UINavigationController!
    var messagesVC: UINavigationController!
    var groupVC: UINavigationController!
    var eventsVC: UINavigationController!
    
    var temporaryNavPop: UIViewController? = nil
    
    var isAskForHelp = false
    var addEditEvent = false
    
    var oldItemSelected = 0
    var currentItemSelected = 0
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        delegate = self

        setupVCs()

        // Réglage « Contraste amélioré » : activation automatique avec VoiceOver tant qu'aucun choix n'est enregistré
        // (sans effet tant que `AccessibilityModeSettings.isContrastModeAvailable` est faux).
        AccessibilityModeSettings.forCurrentUser?.refresh()
        NotificationCenter.default.addObserver(self, selector: #selector(voiceOverStatusChanged),
                                               name: UIAccessibility.voiceOverStatusDidChangeNotification, object: nil)

        // --- FIX POUR IPHONE 17 / iOS 15+ (Fond blanc & Layout) ---
        let itemsCount = CGFloat(self.tabBar.items?.count ?? 5)
        let indicatorWidth = UIScreen.main.bounds.width / itemsCount
        let indicatorImage = createSelectionIndicator(color: UIColor.appOrange, size: CGSize(width: indicatorWidth, height: 49), lineWidth: 2)

        if #available(iOS 15.0, *) {
            let appearance = UITabBarAppearance()
            appearance.configureWithOpaqueBackground()
            appearance.backgroundColor = UIColor.white
            appearance.shadowColor = UIColor.clear // Optionnel : supprime la ligne grise fine si besoin
            
            // Selection indicator replacement logic native style
            appearance.selectionIndicatorImage = indicatorImage

            // On applique la configuration aux états "standard" et "scrollEdge" (quand on scroll en bas)
            self.tabBar.standardAppearance = appearance
            self.tabBar.scrollEdgeAppearance = appearance
            self.tabBar.tintColor = UIColor.appOrange
        } else {
            // Fallback pour les anciennes versions
            view.backgroundColor = UIColor.white
            UITabBar.appearance().tintColor = UIColor.appOrange
            UITabBar.appearance().barTintColor = UIColor.white
            UITabBar.appearance().isTranslucent = false
            UITabBar.appearance().selectionIndicatorImage = indicatorImage
        }
        // ---------------------------------------------------------
        
        AnalyticsLoggerManager.updateAnalyticsWitUser()
        
        //Notif for changing neighborhood list to discover and select tab
        NotificationCenter.default.addObserver(self, selector: #selector(showDiscoverNeighborhoods), name: NSNotification.Name(rawValue: kNotificationNeighborhoodShowDiscover), object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(showMyNeighborhoods), name: NSNotification.Name(rawValue: kNotificationNeighborhoodShowMy), object: nil)
        
        //Show Events from home tab clicks
        NotificationCenter.default.addObserver(self, selector: #selector(showDiscoverEvents), name: NSNotification.Name(rawValue: kNotificationEventShowDiscover), object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(showMyEvents), name: NSNotification.Name(rawValue: kNotificationEventShowMy), object: nil)
        
        //Notif for changing contrig / solicitation
        NotificationCenter.default.addObserver(self, selector: #selector(showActionsSolicitations), name: NSNotification.Name(rawValue: kNotificationActionShowSolicitation), object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(showActionsContrib), name: NSNotification.Name(rawValue: kNotificationActionShowContrib), object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(showActionsMyActions), name: NSNotification.Name(rawValue: kNotificationActionShowMyActions), object: nil)
        
        //Update message badge count
        NotificationCenter.default.addObserver(self, selector: #selector(updateBadgeCount(_:)), name: NSNotification.Name(rawValue: kNotificationMessagesUpdateCount), object: nil)
    }
    
    @objc func showDiscoverNeighborhoods() {
        if let vc = groupVC.topViewController as? NeighborhoodHomeViewController {
            vc.setDiscoverFirst()
        }
        self.selectedIndex = MainTab.groups.rawValue
        self.boldSelectedItem()
        Logger.print("***** discover group : \(groupVC.topViewController)")
    }
    
    @objc func showMyNeighborhoods() {
        if let vc = groupVC.topViewController as? NeighborhoodHomeViewController {
            vc.setDiscoverFirst()
        }
        self.selectedIndex = MainTab.groups.rawValue
        self.boldSelectedItem()
        Logger.print("***** My group : \(groupVC.topViewController)")
    }
    
    @objc func showDiscoverEvents() {
        if let vc = eventsVC.topViewController as? EventListMainV2ViewController {
        }
        self.selectedIndex = MainTab.events.rawValue
        self.boldSelectedItem()
        Logger.print("***** discover Events ")
    }
    
    @objc func showMyEvents() {
        if let vc = eventsVC.topViewController as? EventListMainV2ViewController {
        }
        self.selectedIndex = MainTab.events.rawValue
        self.boldSelectedItem()
        Logger.print("***** My Events ")
    }
    
    @objc func showActionsContrib() {
        if let vc = actionsVC.topViewController as? ActionsMainHomeViewController {
            vc.setContributionsFirst()
        }
        self.selectedIndex = MainTab.actions.rawValue
        self.boldSelectedItem()
    }
    
    @objc func showActionsDemand() {
        if let vc = actionsVC.topViewController as? ActionsMainHomeViewController {
            vc.setSolicitationsFirst()
        }
        self.selectedIndex = MainTab.actions.rawValue
        self.boldSelectedItem()
    }

    @objc func showActionsMyActions() {
        if let vc = actionsVC.topViewController as? ActionsMainHomeViewController {
            vc.action_myActions(nil)
        }
        self.selectedIndex = MainTab.actions.rawValue
        self.boldSelectedItem()
    }
    
    @objc func showHome() {
        self.selectedIndex = MainTab.home.rawValue
        self.boldSelectedItem()
    }
    
    @objc func showActionsSolicitations() {
        if let vc = actionsVC.topViewController as? ActionsMainHomeViewController {
            vc.setSolicitationsFirst()
        }
        self.selectedIndex = MainTab.actions.rawValue
        self.boldSelectedItem()
    }
    
    @objc func updateBadgeCount(_ notification: Notification) {
        if let badge = UserDefaults.badgeCount, badge > 0 {
            let newValue = badge > 9 ? "9+" : "\(badge)"
            messagesVC.tabBarItem.badgeValue = newValue
            UIApplication.shared.applicationIconBadgeNumber = badge
        }
        else {
            messagesVC.tabBarItem.badgeValue = nil
            UIApplication.shared.applicationIconBadgeNumber = 0
        }
        if let badge = UserDefaults.groupBadgeCount, badge > 0 {
            let newValue = badge > 9 ? "9+" : "\(badge)"
            groupVC.tabBarItem.badgeValue = newValue
        }
        else {
            groupVC.tabBarItem.badgeValue = nil
        }
    }
    
    @objc private func voiceOverStatusChanged() {
        AccessibilityModeSettings.forCurrentUser?.refresh()
    }

    func setupVCs() {
        
        let _homeVC = UIStoryboard.init(name: StoryboardName.main, bundle: nil).instantiateViewController(withIdentifier: "homev2vc")
        homeVC = UINavigationController.init(rootViewController: _homeVC)
        homeVC.isNavigationBarHidden = true
        homeVC.tabBarItem.title = "tabbar_home".localized
        homeVC.tabBarItem.accessibilityLabel = "tabbar_home".localized
        homeVC.tabBarItem.tag = MainTab.home.rawValue
        homeVC.tabBarItem.image = UIImage.init(named: "ic_home_off")?.withRenderingMode(.alwaysOriginal)
        homeVC.tabBarItem.selectedImage = UIImage.init(named: "ic_home_on")
        
        let _giftsVC = UIStoryboard.init(name: StoryboardName.actions, bundle: nil).instantiateViewController(withIdentifier: "home_actions_vc")
        actionsVC = UINavigationController.init(rootViewController: _giftsVC)
        actionsVC.isNavigationBarHidden = true
        actionsVC.tabBarItem.title = "tabbar_gifts".localized
        actionsVC.tabBarItem.image = UIImage.init(named: "ic_gifts_off")?.withRenderingMode(.alwaysOriginal)
        actionsVC.tabBarItem.selectedImage = UIImage.init(named: "ic_gifts_on")
        actionsVC.tabBarItem.tag = MainTab.actions.rawValue
        
        let  _msgVC = UIStoryboard.init(name: StoryboardName.messages, bundle: nil).instantiateViewController(withIdentifier: "home_messages_vc")
        messagesVC = UINavigationController.init(rootViewController: _msgVC)
        messagesVC.isNavigationBarHidden = true
        messagesVC.tabBarItem.title = "tabbar_messages".localized
        messagesVC.tabBarItem.image = UIImage.init(named: "ic_message_off")?.withRenderingMode(.alwaysOriginal)
        messagesVC.tabBarItem.selectedImage = UIImage.init(named: "ic_message_on")
        messagesVC.tabBarItem.tag = MainTab.messages.rawValue
        //messagesVC.tabBarItem.badgeColor = .appOrangeLight
        
        let _groupVC = UIStoryboard.init(name: StoryboardName.neighborhood, bundle: nil).instantiateViewController(withIdentifier: "home_new_group_vc")
        groupVC = UINavigationController.init(rootViewController: _groupVC)
        groupVC.isNavigationBarHidden = true
        groupVC.tabBarItem.title = "tabbar_groups".localized
        groupVC.tabBarItem.image = UIImage.init(named: "ic_group_off")?.withRenderingMode(.alwaysOriginal)
        groupVC.tabBarItem.selectedImage = UIImage.init(named: "ic_group_on")
        groupVC.tabBarItem.tag = MainTab.groups.rawValue
        
        let _eventsVC = UIStoryboard.init(name: StoryboardName.event, bundle: nil).instantiateViewController(withIdentifier: "home_new_events_vc")
        eventsVC = UINavigationController.init(rootViewController: _eventsVC)
        eventsVC.isNavigationBarHidden = true
        eventsVC.tabBarItem.title = "tabbar_events".localized
        eventsVC.tabBarItem.image = UIImage.init(named: "ic_event_off")?.withRenderingMode(.alwaysOriginal)
        eventsVC.tabBarItem.selectedImage = UIImage.init(named: "ic_event_on")
        eventsVC.tabBarItem.tag = MainTab.events.rawValue
        
        viewControllers = [homeVC, actionsVC, eventsVC, messagesVC, groupVC]
        
        // FIX: On attend que le cycle de layout initial soit terminé pour appliquer le style
        // Cela règle le problème des icones qui s'empilent à gauche au démarrage
        DispatchQueue.main.async {
            self.boldSelectedItem()
        }
    }
    
    @objc func boldSelectedItem() {
        let regularFont = ApplicationTheme.getFontNunitoLight(size: 13)
        let regularTextAttr: [NSAttributedString.Key : Any] = [NSAttributedString.Key.foregroundColor: UIColor.appGris112, NSAttributedString.Key.font: regularFont]
        
        if let items = tabBar.items {
            for item in items {
                item.setTitleTextAttributes(regularTextAttr, for: .normal)
            }
        }
        
        let selectedFont = ApplicationTheme.getFontNunitoLight(size: 13) // Si tu as une font Bold, mets la ici
        let selectionTextAttr: [NSAttributedString.Key : Any] = [NSAttributedString.Key.foregroundColor: UIColor.appOrange, NSAttributedString.Key.font: selectedFont]
        
        tabBar.selectedItem?.setTitleTextAttributes(selectionTextAttr, for: .normal)
        
        
        //Analytics
        if oldItemSelected == currentItemSelected {
            return
        }
        
        switch MainTab(rawValue: currentItemSelected) {
        case .home:
            AnalyticsLoggerManager.logEvent(name: Action_Tabbar_home)
        case .actions:
            AnalyticsLoggerManager.logEvent(name: Action_Tabbar_help)
        case .events:
            AnalyticsLoggerManager.logEvent(name: Action_Tabbar_events)
        case .messages:
            AnalyticsLoggerManager.logEvent(name: Action_Tabbar_messages)
        case .groups:
            AnalyticsLoggerManager.logEvent(name: Action_Tabbar_groups)
        case .none:
            break
        }
    }
}


//MARK: - UITabBarControllerDelegate -
extension MainTabbarViewController: UITabBarControllerDelegate {
    
    func tabBarController(_ tabBarController: UITabBarController, shouldSelect viewController: UIViewController) -> Bool {
        return true
    }
    
    override func tabBar(_ tabBar: UITabBar, didSelect item: UITabBarItem) {
        oldItemSelected = currentItemSelected
        currentItemSelected = item.tag
        boldSelectedItem()
        
        switch MainTab(rawValue: item.tag) {
        case .home:
            NotificationCenter.default.post(name: NSNotification.Name(kNotificationHomeUpdate), object: nil)
        case .actions:
            NotificationCenter.default.post(name: NSNotification.Name(kNotificationActionsUpdate), object: nil)
        case .events:
            NotificationCenter.default.post(name: NSNotification.Name(kNotificationEventsUpdate), object: nil)
        case .messages:
            NotificationCenter.default.post(name: NSNotification.Name(kNotificationMessagesUpdate), object: nil)
        case .groups:
            NotificationCenter.default.post(name: NSNotification.Name(kNotificationNeighborhoodsUpdate), object: nil)
        case .none:
            break
        }
    }
}

extension MainTabbarViewController {
    func setTabBar(hidden: Bool, animated: Bool, duration: TimeInterval) {
        let tabBarHeight = tabBar.frame.size.height
        let offsetY = hidden ? tabBarHeight : -tabBarHeight
        let endFrame = tabBar.frame.offsetBy(dx: 0, dy: offsetY)

        UIView.animate(withDuration: animated ? duration : 0.0, animations: {
            self.tabBar.frame = endFrame
        }, completion: { finished in
            if finished {
                self.tabBar.isHidden = hidden
            }
        })
    }

    private func createSelectionIndicator(color: UIColor, size: CGSize, lineWidth: CGFloat) -> UIImage? {
        UIGraphicsBeginImageContextWithOptions(size, false, 0)
        color.setFill()
        UIRectFill(CGRect(x: 0, y: 0, width: size.width, height: lineWidth))
        let image = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()
        return image
    }
}
