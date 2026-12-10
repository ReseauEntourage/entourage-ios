//
//  EventSheetContent.swift
//  entourage
//
//  Contenu des fiches « Bon à savoir » du participant (change improve-event-journey).
//  Le contenu est codé ici, en français seul, pas dans les fichiers de traduction : une fiche est une donnée
//  et le repli sur le français vaut pour les 9 langues de l'app. Textes repris des écrans `V2-Fiche-*` de la
//  maquette, en vouvoiement.
//

import Foundation

/// Un bloc de contenu d'une fiche, dans l'ordre d'affichage.
enum EventSheetBlock: Equatable {
    /// Questions en italique orange avec un trait à gauche (« Peut-être que vous vous posez des questions »).
    case questions([String])
    /// Paragraphe courant.
    case paragraph(String)
    /// Section : tuile d'icône, titre et texte.
    case section(symbol: String, title: String, text: String)
    /// Encart orange (fond orange, texte blanc) : mot-clé en gras puis le reste.
    case banner(bold: String, text: String)
    /// Encadré de repères : titre puis lignes cochées (mot-clé en gras, suite).
    case tips(title: String, items: [EventSheetTip])
    /// Encadré beige : titre avec cœur, puis texte.
    case highlight(title: String, text: String)
    /// Questions-réponses repliables ; la première est dépliée à l'ouverture.
    case faq([EventSheetFAQItem])
    /// Encadré beige avec une bulle de discussion : titre puis texte (« Une autre question ? »).
    case contactCard(title: String, text: String)
    /// Encadré beige : titre puis questions qui ouvrent la fiche `sheetId` (« Questions fréquentes »).
    case sheetLinks(title: String, questions: [String], sheetId: String)
}

struct EventSheetFAQItem: Equatable {
    let question: String
    let answer: String
}

/// Bouton secondaire au-dessus de « Retour à l'événement ».
enum EventSheetFooterAction: Equatable {
    case none
    /// « Écrire à l'équipe Entourage » : conversation privée avec le contact Entourage de la personne.
    case writeToTeam
}

struct EventSheetTip: Equatable {
    let bold: String
    let text: String
}

/// Photo de tête d'une fiche : le nom de l'image dans `Events.xcassets` et sa description pour VoiceOver.
struct EventSheetHeroImage: Equatable {
    let asset: String
    let description: String
}

/// Contenu complet d'une fiche : en-tête, photo de tête et blocs.
struct EventSheetContent: Equatable {
    let title: String
    let subtitle: String?
    /// Photo de tête (180 pt, coins arrondis) ; nil : pas de photo (la fiche « Questions fréquentes » de la maquette n'en a pas).
    let heroImage: EventSheetHeroImage?
    let blocks: [EventSheetBlock]
    var footerAction: EventSheetFooterAction = .none
}

enum EventSheetContentCatalog {

    static func content(forSheetId id: String) -> EventSheetContent? {
        switch id {
        case "welcome": return welcome
        case "how-it-works": return howItWorks
        case "safe-space": return safeSpace
        case "going-alone": return goingAlone
        case "faq": return faq
        default: return nil
        }
    }

    private static let welcome = EventSheetContent(
        title: "Vous êtes bienvenu·e",
        subtitle: "Peut-être que vous vous posez des questions.",
        heroImage: EventSheetHeroImage(asset: "event_sheet_welcome",
                                       description: "Un groupe joue au basket et rit, les bras levés"),
        blocks: [
            .questions([
                "Est-ce que je vais avoir des choses à dire ?",
                "Est-ce que je vais me sentir à ma place ?",
                "Est-ce que les autres ne vont pas me juger ?"
            ]),
            .paragraph("Ces questions sont normales. Elles traversent l'esprit de beaucoup de personnes avant d'arriver, y compris celles qui viennent depuis longtemps."),
            .section(symbol: "person.2", title: "Il n'y a pas de profil idéal",
                     text: "Ces événements rassemblent des personnes de toutes situations, de tous horizons, avec des parcours très différents. C'est ce mélange qui crée des rencontres qu'on ne fait nulle part ailleurs."),
            .section(symbol: "eye", title: "Pas de bonne façon d'être",
                     text: "Pas de bonne façon de parler. Vous avez le droit de rester silencieux·se, d'écouter, d'observer. Et quand même de repartir avec quelque chose."),
            .banner(bold: "Venez comme vous êtes.",
                    text: " Le simple fait d'être ensemble (partager un moment, un espace, un café), ça compte. C'est tout ce qu'on vous demande.")
        ]
    )

    private static let howItWorks = EventSheetContent(
        title: "Comment ça se passe, un événement Entourage ?",
        subtitle: nil,
        heroImage: EventSheetHeroImage(asset: "event_sheet_how_it_works",
                                       description: "Des participants partagent un petit-déjeuner autour d'une table"),
        blocks: [
            .banner(bold: "Tout le monde est le bienvenu.",
                    text: " C'est un temps convivial de rencontre : il n'y a pas de pression, chacun participe comme il le sent."),
            .section(symbol: "person.2", title: "Qui organise",
                     text: "Un habitant du quartier, une association ou l'équipe Entourage. L'organisateur est présent du début à la fin."),
            .section(symbol: "cup.and.saucer", title: "Ce qui se passe",
                     text: "Il y a toujours une activité (un jeu, un atelier, un repas), mais rien d'obligatoire. Vous pouvez participer, ou simplement discuter à côté."),
            .section(symbol: "heart", title: "Qui est là",
                     text: "Des voisins, des habitués, des curieux, des personnes de tous horizons. C'est ce mélange qui rend ces moments uniques."),
            .sheetLinks(title: "Questions fréquentes",
                        questions: ["C'est gratuit ?", "Et si je ne parle pas bien français ?"],
                        sheetId: "faq")
        ]
    )

    // Le bouton « Écrire à l'équipe Entourage » ouvre une conversation privée avec le contact Entourage (décision du PM).
    private static let safeSpace = EventSheetContent(
        title: "Un espace bienveillant et sécurisé",
        subtitle: "Les événements Entourage sont des espaces de rencontre fondés sur le respect mutuel. Tout le monde y est accueilli avec bienveillance, quelle que soit sa situation, son origine, sa façon de parler ou de se présenter.",
        heroImage: EventSheetHeroImage(asset: "event_sheet_safe_space",
                                       description: "Un groupe se fait un câlin collectif au bord d'un canal"),
        blocks: [
            .section(symbol: "face.smiling", title: "Un organisateur présent",
                     text: "L'organisateur ou l'organisatrice est là tout au long du moment. Si quelque chose vous met mal à l'aise, vous pouvez vous adresser à lui ou à elle directement et en toute confiance. Vous n'avez pas à gérer ça seul·e."),
            .section(symbol: "rectangle.portrait.and.arrow.right", title: "Vous pouvez partir à tout moment",
                     text: "Si vous ne vous sentez pas bien, vous êtes libre de partir. Sans vous justifier, sans prévenir. Votre confort passe avant tout."),
            .section(symbol: "questionmark.circle", title: "L'équipe Entourage est joignable",
                     text: "Pour signaler quelque chose après l'événement, ou si vous avez besoin d'un soutien, contactez l'équipe Entourage depuis l'application. Vos retours nous aident à garder ces espaces des lieux où tout le monde se sent bien.")
        ],
        footerAction: .writeToTeam
    )

    private static let goingAlone = EventSheetContent(
        title: "Et si j'y vais seul·e ?",
        subtitle: "Vous n'avez pas forcément quelqu'un à emmener avec vous. C'est tout à fait normal, et c'est tout à fait bien.",
        heroImage: EventSheetHeroImage(asset: "event_sheet_going_alone",
                                       description: "Des voisins discutent assis sur des bancs dans la rue"),
        blocks: [
            .paragraph("Un événement Entourage est justement fait pour ça : venir comme on est, et repartir avec un peu plus que ce qu'on avait en arrivant. Une conversation inattendue, un prénom qu'on n'oublie pas, une rencontre avec quelqu'un dont le parcours est très différent du sien."),
            .section(symbol: "face.smiling", title: "Si vous venez seul·e",
                     text: "Vous ne serez pas livré·e à vous-même. L'organisateur ou l'organisatrice est toujours présent·e : dites-lui que c'est votre première fois. Ça suffit souvent à lancer le moment."),
            .tips(title: "Quelques repères si vous êtes timide", items: [
                EventSheetTip(bold: "Arriver à l'heure", text: " : c'est le moment où tout le monde se retrouve, les présentations se font naturellement."),
                EventSheetTip(bold: "Se donner une petite tâche", text: " pour se sentir à sa place : prendre un café, aider à installer des chaises."),
                EventSheetTip(bold: "Chercher quelqu'un qui a l'air de chercher aussi", text: " : vous avez déjà quelque chose en commun.")
            ]),
            .section(symbol: "person.2", title: "Si vous voulez venir accompagné·e",
                     text: "Des proches, des voisins, des collègues à qui ça pourrait plaire ? Proposez-leur. Venir à deux ou en petit groupe, c'est aussi une belle façon de partager quelque chose de différent."),
            .highlight(title: "Il y a de la place pour tout le monde", text: "Dans tous les cas, l'événement est ouvert.")
        ]
    )

    // Textes fournis par le PM (10 décembre 2026), en vouvoiement. Le dernier titre de la maquette
    // (« Je ne suis pas à l'aise avec l'application ») est remplacé par le texte fourni.
    private static let faq = EventSheetContent(
        title: "Vos questions avant l'événement",
        subtitle: nil,
        heroImage: nil,
        blocks: [
            .faq([
                EventSheetFAQItem(question: "C'est gratuit ?",
                                  answer: "Oui, les événements Entourage sont gratuits."),
                EventSheetFAQItem(question: "Est-ce qu'il faut apporter quelque chose ?",
                                  answer: "Ce n'est pas obligatoire. Si l'organisateur a prévu quelque chose de particulier, il le précisera dans la description de l'événement. En cas de doute, vous pouvez lui poser la question directement depuis l'application."),
                EventSheetFAQItem(question: "Est-ce qu'il y a à manger ou à boire ?",
                                  answer: "Ça dépend des événements. Certains sont autour d'un repas partagé, d'autres autour d'un café ou d'une activité. Consultez la description de l'événement pour le savoir."),
                EventSheetFAQItem(question: "Et si je ne parle pas bien français ?",
                                  answer: "Vous êtes le bienvenu·e. Les échanges se font naturellement, sans pression. On trouve toujours un moyen de se comprendre."),
                EventSheetFAQItem(question: "Est-ce que je peux venir avec mes enfants ?",
                                  answer: "Cela dépend de l'événement. Vérifiez la description ou posez la question à l'organisateur ou l'organisatrice depuis l'application."),
                EventSheetFAQItem(question: "Et si j'ai un empêchement de dernière minute ?",
                                  answer: "Pas de souci. Pensez simplement à annuler votre inscription depuis l'application pour que l'organisateur puisse s'organiser."),
                EventSheetFAQItem(question: "Je n'ai pas de smartphone ou je ne suis pas très à l'aise avec l'application.",
                                  answer: "Vous pouvez contacter l'équipe Entourage, elle est là pour vous aider.")
            ]),
            .contactCard(title: "Une autre question ?",
                         text: "Posez-la à l'organisateur depuis la page de l'événement, ou écrivez à l'équipe Entourage.")
        ]
    )
}
