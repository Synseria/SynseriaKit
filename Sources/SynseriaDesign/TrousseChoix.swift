// Engendré par Synseria-Design — jamais édité à la main : https://github.com/Synseria/SynseriaKit
import SwiftUI

// Les choix de la trousse : interrupteur, segmenté, case ronde et radio, puces, barre des onglets de
// réglages. Un groupe est un seul arrêt de Tab ; les flèches déplacent le choix.

// MARK: - L'interrupteur

/// L'interrupteur de la trousse (`.tg`) : une pilule de `largeur-interrupteur` × `hauteur-case`, le
/// pouce de `diametre-rond` ; actif, plein `accent`. Le pouce s'allonge sous le doigt.
public struct Interrupteur: ToggleStyle {
    /// Le libellé après l'interrupteur, sinon avant, comme le système.
    public var libelleApres = false
    /// Le petit (`.tg.petit`) : celui d'une option posée à droite d'un titre, le libellé en méta.
    public var petit = false

    public init(libelleApres: Bool = false, petit: Bool = false) {
        self.libelleApres = libelleApres
        self.petit = petit
    }

    public func makeBody(configuration: Configuration) -> some View {
        CorpsDeLInterrupteur(configuration: configuration, libelleApres: libelleApres, petit: petit)
    }
}

extension ToggleStyle where Self == Interrupteur {
    public static var interrupteur: Interrupteur { Interrupteur() }
    public static var petitInterrupteur: Interrupteur { Interrupteur(petit: true) }
}

private struct CorpsDeLInterrupteur: View {
    let configuration: ToggleStyleConfiguration
    let libelleApres: Bool
    let petit: Bool
    @Environment(\.isEnabled) private var actif
    @Environment(\.labelsVisibility) private var libelles

    var body: some View {
        HStack(spacing: petit ? Jetons.espace2 : Jetons.espace3) {
            if libelles != .hidden, !libelleApres { configuration.label }
            // Un bouton : Tab et espace comme l'interrupteur du système, l'anneau de la trousse ; un
            // clic relâché hors de la piste ne bascule rien.
            Button { configuration.isOn.toggle() } label: { EmptyView() }
                .buttonStyle(PisteDInterrupteur(allume: configuration.isOn, petit: petit))
                .focusEffectDisabled()
                .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
            if libelles != .hidden, libelleApres { configuration.label }
        }
        .font((petit ? Jetons.typoMeta : Jetons.typoCorps).font)
        // Le grisé d'un tout, comme `opacity` en CSS : sans groupe, chaque couche pâlit sur l'autre.
        .compositingGroup()
        .opacity(actif ? 1 : Jetons.opaciteDesactive)
    }
}

private struct PisteDInterrupteur: ButtonStyle {
    let allume: Bool
    let petit: Bool

    func makeBody(configuration: Configuration) -> some View { Corps(allume: allume, petit: petit, appuye: configuration.isPressed) }

    private struct Corps: View {
        let allume: Bool
        let petit: Bool
        let appuye: Bool
        @Environment(\.isEnabled) private var actif
        @Environment(\.isFocused) private var focalise
        @Environment(\.etatImpose) private var impose
        @Environment(\.couleursSynseria) private var c
        @State private var survoleALaSouris = false

        /// La piste (deux fois sa hauteur de long : le pouce y court d'une hauteur) et le pouce ; le
        /// jeu du pouce : la piste moins le pouce, de part et d'autre.
        private var hauteur: CGFloat { petit ? Jetons.diametreRond : Jetons.hauteurCase }
        private var pouce: CGFloat { petit ? Jetons.diametrePouce : Jetons.diametreRond }
        private var jeu: CGFloat { (hauteur - pouce) / 2 }

        // Grisé, rien ne réagit (`pointer-events:none`).
        private var presse: Bool { actif && (impose?.presse ?? appuye) }
        private var survole: Bool { actif && (impose?.survole ?? survoleALaSouris) }

        var body: some View {
            let allonge = presse ? Jetons.espace1 : 0
            Capsule()
                .fill(fond.couleur)
                .frame(width: hauteur * 2, height: hauteur)
                .overlay(alignment: .leading) {
                    Capsule()
                        .fill(Jetons.Parametres.pouceInterrupteur.rvb.couleur)
                        .frame(width: pouce + allonge, height: pouce)
                        .padding(.leading, jeu)
                        .offset(x: allume ? hauteur - allonge : 0)
                }
                .anneauDeFocus(Capsule(), visible: actif && (impose?.focus ?? focalise))
                .contentShape(.capsule)
                .onHover { survoleALaSouris = $0 }
                .curseurDeClic(actif)
                .animation(Jetons.courbeSortie.animation(Jetons.dureeNormale), value: allume)
                .animation(Jetons.courbeStandard.animation(Jetons.dureeRapide), value: presse)
        }

        private var fond: Jetons.RVB {
            if allume { return survole ? c.accentSurvol : c.accent }
            return c.piste(survolee: survole)
        }
    }
}

// MARK: - Le segmenté

/// Le segmenté (`.sg`), le sélecteur par défaut de la trousse : un choix parmi quelques options, sur une
/// piste creuse aux coins doux ; le cran choisi sur le fond du choix, l'accent en texte. Une option qui
/// porte un symbole ne montre son libellé que choisie, les autres leur symbole seul (le libellé en
/// infobulle). Une option indisponible garde sa place, grisée, jamais choisie et sautée par les flèches,
/// sa raison en infobulle. Un seul arrêt de Tab, sans anneau : les flèches déplacent le choix, qui dit
/// où est le clavier ; le segmenté les tient le temps de son focus (`FlechesDuChoix`).
public struct Segmente<Valeur: Hashable>: View {
    public struct Option {
        public let valeur: Valeur
        public let libelle: String
        public var symbole: String?
        /// L'infobulle du cran : la raison d'une option indisponible, sinon un détail.
        public var aide: String?
        public var disponible: Bool
        /// Un nombre après le libellé (`.compte`), en chiffres tabulaires ; il passe en infobulle quand
        /// la rangée ne le tient plus, l'air des crans rendu.
        public var compte: String?
        /// Le raccourci de l'option, dit en touche après son libellé.
        public var touche: String?

        public init(valeur: Valeur, libelle: String, symbole: String? = nil, aide: String? = nil, disponible: Bool = true,
                    compte: String? = nil, touche: String? = nil) {
            (self.valeur, self.libelle, self.symbole, self.aide) = (valeur, libelle, symbole, aide)
            (self.disponible, self.compte, self.touche) = (disponible, compte, touche)
        }
    }

    public let titre: String
    public let options: [Option]
    public var taille: TailleDeSegmente
    /// Toute la largeur offerte (`.sg.etire`) : des crans égaux tant que chacun y tient ; avec des
    /// symboles, le choisi prend la place que les autres laissent.
    public var etire: Bool
    /// Faux : les symboles seuls, le choisi compris, chaque libellé en infobulle (`.sg.symboles` : une
    /// place trop étroite pour un nom).
    public var libelleDuChoisi: Bool
    @Binding public var selection: Valeur

    public init(titre: String, options: [Option], taille: TailleDeSegmente = .compacte, etire: Bool = false,
                libelleDuChoisi: Bool = true, selection: Binding<Valeur>) {
        self.titre = titre
        self.options = options
        self.taille = taille
        self.etire = etire
        self.libelleDuChoisi = libelleDuChoisi
        self._selection = selection
    }
    @Environment(\.couleursSynseria) private var c
    @Environment(\.choixEteint) private var eteint
    @FocusState private var focalise: Bool

    public var body: some View {
        Group {
            // Les comptes tombent après l'air des crans, jamais un libellé coupé pour garder un chiffre.
            if options.contains(where: { $0.compte != nil }) {
                ViewThatFits(in: .horizontal) {
                    rangee(air: Jetons.espace2, comptes: true)
                    rangee(air: 0, comptes: true)
                    rangee(air: Jetons.espace2, comptes: false)
                }
            } else {
                rangee(air: Jetons.espace2, comptes: true)
            }
        }
        .padding(Self.marge)
        // Le rayon de la piste = celui des crans + sa marge, pour des coins concentriques.
        .background(c.creux.couleur, in: .rect(cornerRadius: Jetons.rayon1 + Self.marge, style: .circular))
        // ←→ déplacent le cran choisi lui-même ; au clic, le champ en cours garde le clavier.
        .focusable(interactions: .activate)
        .focused($focalise)
        .focusEffectDisabled()
        .preference(key: FlechesDuChoix.self, value: focalise)
        .onKeyPress(.leftArrow) { deplacer(-1) }
        .onKeyPress(.rightArrow) { deplacer(1) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(titre)
    }

    /// La marge de la piste autour des crans, et leur écart.
    private static var marge: CGFloat { Jetons.espace1 / 2 }

    /**
     * Les crans sur leur rangée - `air` : celui qu'un cran ajoute à son contenu ; `comptes` faux : les comptes en infobulle
     */
    private func rangee(air: CGFloat, comptes: Bool) -> some View {
        let symboles = options.contains { $0.symbole != nil }
        return RangeeDeSegmente(espacement: Self.marge, etire: etire,
                                auChoisi: symboles && libelleDuChoisi ? options.firstIndex { $0.valeur == selection } : nil,
                                air: air) {
            ForEach(options, id: \.valeur) { option in
                let choisi = option.disponible && option.valeur == selection
                let nomme = option.symbole == nil || choisi && libelleDuChoisi
                Button { if option.disponible { selection = option.valeur } } label: {
                    contenu(option, nomme: nomme, choisi: choisi, compte: comptes ? option.compte : nil)
                }
                .buttonStyle(CranDeSegmente(choisi: choisi, eteint: eteint, taille: taille))
                .focusable(false)
                .disabled(!option.disponible)
                .help(aide(option, nomme: nomme, comptes: comptes))
                .accessibilityLabel(option.libelle)
                .accessibilityAddTraits(choisi ? .isSelected : [])
                .anchorPreference(key: CadresDesCrans.self, value: .bounds) { [AnyHashable(option.valeur): $0] }
            }
        }
    }

    private func contenu(_ option: Option, nomme: Bool, choisi: Bool, compte: String?) -> some View {
        let typo = taille == .barre ? Jetons.typoCorps : Jetons.typoMeta
        return HStack(spacing: taille == .barre ? Jetons.espace2 : Jetons.espace1) {
            if let symbole = option.symbole {
                Image(systemName: symbole)
                    .font(taille == .barre ? .system(size: Jetons.tailleIcone) : typo.font)
                    .frame(height: taille == .barre ? Jetons.tailleIcone : typo.interligne)
            }
            if nomme {
                Text(option.libelle)
                if let compte {
                    Text(compte).monospacedDigit().foregroundStyle(choisi ? AnyShapeStyle(.foreground) : AnyShapeStyle(c.encre3.couleur))
                }
                // La touche déborde sur l'air du cran, sans le grandir.
                if let touche = option.touche { ToucheDeClavier(touche: touche).frame(height: typo.interligne) }
            }
        }
        .font(typo.font)
        .lineLimit(1)
        .minimumScaleFactor(Jetons.typoMicro.taille / typo.taille)
    }

    /**
     * Infobulle d'un cran - La raison d'une option indisponible (son libellé caché, sans raison) ; sinon son compte s'il ne se voit pas, puis son détail, ou son libellé caché
     */
    private func aide(_ option: Option, nomme: Bool, comptes: Bool) -> String {
        //Raison d'une option indisponible
        guard option.disponible else { return option.aide ?? (nomme ? "" : option.libelle) }

        //Compte caché, dit avec son libellé
        let cache = option.compte.flatMap { comptes && nomme ? nil : "\(option.libelle) : \($0)" }

        //Retour du compte et du détail, ou du libellé que le cran ne montre pas
        return [cache, option.aide ?? (nomme || cache != nil ? nil : option.libelle)].compactMap { $0 }.joined(separator: "\n")
    }

    /**
     * Gestion d'une flèche - Le choix passe au cran disponible voisin ; au bout, la touche revient au système
     */
    private func deplacer(_ pas: Int) -> KeyPress.Result {
        //Cran où mène la flèche, rien au bout
        let depart = options.firstIndex { $0.valeur == selection }
        guard let rang = FlechesDuChoix.cible(depuis: depart, pas: pas, disponibles: options.map(\.disponible)) else { return .ignored }

        //Choix du cran
        selection = options[rang].valeur
        return .handled
    }
}

/// Les flèches d'un groupe de choix : il les tient le temps de son focus (la préférence, que l'app lit par
/// `onPreferenceChange` quand elle ne teinte qu'un choix par fenêtre), et `cible` dit où elles mènent.
public struct FlechesDuChoix: PreferenceKey {
    public static var defaultValue: Bool { false }
    public static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }

    /**
     * Rang où mène une flèche - Le disponible suivant (`pas` = ±1), sans boucler ; sans choix (une sélection mixte), le premier ou le dernier ; nil au bout
     */
    public static func cible(depuis rang: Int?, pas: Int, disponibles: [Bool]) -> Int? {
        //Premier rang essayé
        var essai = rang.map { $0 + pas } ?? (pas > 0 ? 0 : disponibles.count - 1)

        //Parcours jusqu'au premier disponible
        while disponibles.indices.contains(essai) {
            //Arrêt sur un disponible
            if disponibles[essai] {
                return essai
            }

            //Rang suivant
            essai += pas
        }

        //Retour du bout atteint
        return nil
    }
}

extension EnvironmentValues {
    /// Le choix d'un groupe qui ne tient pas les flèches de sa fenêtre, quand l'app n'en teinte qu'un :
    /// le cran choisi garde le fond du choix, l'encre sans accent (`.sg.eteint`).
    @Entry public var choixEteint = false
}

/// La taille d'un segmenté. `compacte` : dans un panneau, un inspecteur, une rangée de réglage, au corps
/// `meta`, des crans de `hauteur-case` (`.sg`). `barre` : une barre d'en-tête (les domaines d'une app), au
/// corps courant, des crans de `hauteur-rangee` (`.sg.barre`).
public enum TailleDeSegmente: Sendable { case compacte, barre }

/// Le cadre de chaque cran d'un segmenté, par sa valeur : une app y pose ce qu'elle seule dessine sur un
/// cran (`overlayPreferenceValue`).
public struct CadresDesCrans: PreferenceKey {
    public static var defaultValue: [AnyHashable: Anchor<CGRect>] { [:] }
    public static func reduce(value: inout [AnyHashable: Anchor<CGRect>], nextValue: () -> [AnyHashable: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

/// La rangée des crans d'un segmenté : chacun à sa largeur ; étirée, la largeur offerte se partage.
public struct RangeeDeSegmente: Layout {
    public var espacement: CGFloat
    public var etire: Bool
    /// Le rang du cran qui prend la place laissée (un segmenté à symboles) ; nil : des crans égaux.
    public var auChoisi: Int?
    /// L'air qu'un cran ajoute à son contenu quand la place le permet, et qu'il rend avant que son libellé
    /// ne se coupe.
    public var air: CGFloat

    public init(espacement: CGFloat, etire: Bool, auChoisi: Int?, air: CGFloat = 0) {
        (self.espacement, self.etire, self.auChoisi, self.air) = (espacement, etire, auChoisi, air)
    }

    /// La largeur de chaque cran sur une rangée de `total` points (nil : chacun à son besoin, air compris).
    /// Égaux tant que chacun y tient (ou le reste au choisi), sinon chacun à son besoin et le reste partagé ;
    /// une rangée trop courte rend d'abord l'air de chaque cran, puis les réduit tous en proportion.
    public static func largeurs(besoins: [CGFloat], total: CGFloat?, espacement: CGFloat, auChoisi: Int?, air: CGFloat = 0) -> [CGFloat] {
        guard let total, !besoins.isEmpty else { return besoins }
        let n = CGFloat(besoins.count)
        let place = max(0, total - espacement * (n - 1))
        let somme = besoins.reduce(0, +)
        guard somme <= place else {
            //L'air rendu à parts égales, puis le reste en proportion
            let serre = somme - air * n
            if serre <= place { return besoins.map { $0 - (somme - place) / n } }
            return besoins.map { serre > 0 ? ($0 - air) * place / serre : 0 }
        }
        if let auChoisi, besoins.indices.contains(auChoisi) {
            return besoins.indices.map { $0 == auChoisi ? besoins[$0] + place - somme : besoins[$0] }
        }
        let egale = place / n
        if besoins.allSatisfy({ $0 <= egale }) { return besoins.map { _ in egale } }
        return besoins.map { $0 + (place - somme) / n }
    }

    private func mesures(_ crans: Subviews, largeur: CGFloat?) -> (largeurs: [CGFloat], hauteur: CGFloat) {
        let ideales = crans.map { $0.sizeThatFits(.unspecified) }
        let largeurs = Self.largeurs(besoins: ideales.map { $0.width + air }, total: etire ? largeur : nil, espacement: espacement,
                                     auChoisi: auChoisi, air: air)
        return (largeurs, ideales.map(\.height).max() ?? 0)
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        let (largeurs, hauteur) = mesures(subviews, largeur: proposal.width)
        return CGSize(width: largeurs.reduce(0, +) + espacement * CGFloat(max(0, largeurs.count - 1)), height: hauteur)
    }

    public func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        let (largeurs, _) = mesures(subviews, largeur: bounds.width)
        var x = bounds.minX
        for (cran, largeur) in zip(subviews, largeurs) {
            cran.place(at: CGPoint(x: x, y: bounds.minY), proposal: ProposedViewSize(width: largeur, height: bounds.height))
            x += largeur + espacement
        }
    }
}

/// Un cran de segmenté : le fond du choix et l'accent en texte choisi (l'encre, éteint), l'encre
/// secondaire sinon ; le survol, puis le fond du choix sous la pression. Jamais d'anneau.
private struct CranDeSegmente: ButtonStyle {
    let choisi: Bool
    /// Un autre groupe tient les flèches de la fenêtre (`choixEteint`).
    let eteint: Bool
    let taille: TailleDeSegmente

    func makeBody(configuration: Configuration) -> some View {
        Corps(configuration: configuration, choisi: choisi, eteint: eteint, taille: taille)
    }

    private struct Corps: View {
        let configuration: ButtonStyleConfiguration
        let choisi: Bool
        let eteint: Bool
        let taille: TailleDeSegmente
        @Environment(\.isEnabled) private var actif
        @Environment(\.etatImpose) private var impose
        @Environment(\.couleursSynseria) private var c
        @State private var survoleALaSouris = false

        // Grisé, rien ne réagit (`pointer-events:none`).
        private var survole: Bool { actif && (impose?.survole ?? survoleALaSouris) }
        private var presse: Bool { actif && (impose?.presse ?? configuration.isPressed) }

        var body: some View {
            let forme = RoundedRectangle(cornerRadius: Jetons.rayon1, style: .circular)
            configuration.label
                .foregroundStyle((choisi ? (eteint ? c.encre : c.accentTexte) : survole || presse ? c.encre : c.encre2).couleur)
                // `espace-1` de chaque côté au moins ; la rangée y ajoute l'air (`espace-2` de chaque côté en tout).
                .padding(.horizontal, Jetons.espace1)
                .frame(maxWidth: .infinity)
                .frame(height: taille == .barre ? Jetons.hauteurRangee : Jetons.hauteurCase)
                .background(fond, in: forme)
                .contentShape(forme)
                // Le grisé d'un tout, comme `opacity` en CSS : sans groupe, chaque couche pâlit sur l'autre.
                .compositingGroup()
                .opacity(actif ? 1 : Jetons.opaciteDesactive)
                .onHover { survoleALaSouris = $0 }
                .curseurDeClic(actif)
                .animation(Jetons.courbeStandard.animation(Jetons.dureeRapide), value: survole)
        }

        private var fond: Color {
            if choisi || presse { return c.selection.couleur }
            return survole ? c.survol.couleur : .clear
        }
    }
}

// MARK: - Case ronde et radio

/// La coche de la trousse (`.ck svg`) : le trait de « M5.5 12.5l4.2 4.2L18.5 7.8 » sur 24, à 3,2.
private struct Coche: Shape {
    func path(in rect: CGRect) -> Path {
        let k = rect.width / 24
        var p = Path()
        p.move(to: CGPoint(x: rect.minX + 5.5 * k, y: rect.minY + 12.5 * k))
        p.addLine(to: CGPoint(x: rect.minX + 9.7 * k, y: rect.minY + 16.7 * k))
        p.addLine(to: CGPoint(x: rect.minX + 18.5 * k, y: rect.minY + 7.8 * k))
        return p.strokedPath(StrokeStyle(lineWidth: 3.2 * k, lineCap: .round, lineJoin: .round))
    }
}

/// La case ronde (`.ck`) et la radio (`.rd`) : un rond de `diametre-rond` au trait d'`encre-3` ;
/// cochée, pleine `accent` (la coche ; la radio, un anneau de la plaque). Le libellé après.
public struct CaseRonde: ToggleStyle {
    /// Une radio : le choix d'un groupe, pas une case qu'on coche.
    public var radio = false

    public init(radio: Bool = false) {
        self.radio = radio
    }

    public func makeBody(configuration: Configuration) -> some View { CorpsDeLaCase(configuration: configuration, radio: radio) }
}

private struct CorpsDeLaCase: View {
    let configuration: ToggleStyleConfiguration
    let radio: Bool
    @Environment(\.labelsVisibility) private var libelles

    var body: some View {
        HStack(spacing: Jetons.espace2) {
            Button { configuration.isOn.toggle() } label: { EmptyView() }
                .buttonStyle(RondACocher(coche: configuration.isOn, radio: radio))
                .focusEffectDisabled()
                .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
            if libelles != .hidden { configuration.label.font(Jetons.typoCorps.font) }
        }
    }
}

extension ToggleStyle where Self == CaseRonde {
    public static var caseRonde: CaseRonde { CaseRonde() }
    public static var radio: CaseRonde { CaseRonde(radio: true) }
}

private struct RondACocher: ButtonStyle {
    let coche: Bool
    let radio: Bool

    func makeBody(configuration: Configuration) -> some View {
        ReactionDeCase(diametre: Jetons.diametreRond, cochee: coche, appuye: configuration.isPressed) { survole, presse in
            Dessin(coche: coche, radio: radio, survole: survole, presse: presse)
        }
    }

    private struct Dessin: View {
        let coche: Bool
        let radio: Bool
        let survole: Bool
        let presse: Bool
        @Environment(\.couleursSynseria) private var c
        /// Le trait du rond (`.ck` : 2 px).
        private static let trait: CGFloat = 2

        var body: some View {
            let plein = presse ? c.accentPresse : survole ? c.accentSurvol : c.accent
            let bord = coche ? plein : survole || presse ? c.encre2 : c.encre3
            ZStack {
                // Non cochée, rien dedans : le halo, dessous, en fait un seul disque.
                Circle().fill((coche ? plein : c.encre.voile(0)).couleur)
                if coche && radio {
                    Circle().inset(by: Self.trait).strokeBorder(c.plaque.couleur, lineWidth: Jetons.espace1)
                }
                Circle().strokeBorder(bord.couleur, lineWidth: Self.trait)
                if coche && !radio {
                    Coche().fill(c.texteSurAccent.couleur).frame(width: Jetons.diametreMini, height: Jetons.diametreMini)
                }
            }
            .frame(width: Jetons.diametreRond, height: Jetons.diametreRond)
        }
    }
}

/// Ce qui réagit dans toute case ronde qui se coche (`.ck`, `.rd`, `.rond`), une seule règle : comme
/// un bouton-icône, la main, au survol puis sous le doigt un halo de `hauteur-controle`, le voile de
/// l'encre (`survol` se perdrait dans une rangée survolée), qui ne pousse rien ; la pression la
/// rétrécit ; l'anneau du focus. Toute la case prend le clic, son centre compris.
private struct ReactionDeCase<Dessin: View>: View {
    let diametre: CGFloat
    let cochee: Bool
    let appuye: Bool
    @ViewBuilder let dessin: (_ survole: Bool, _ presse: Bool) -> Dessin
    @Environment(\.isEnabled) private var actif
    @Environment(\.isFocused) private var focalise
    @Environment(\.etatImpose) private var impose
    @Environment(\.couleursSynseria) private var c
    @State private var survoleALaSouris = false

    /// Le halo déborde de la case d'autant tout autour : `hauteur-controle` autour de `diametre-rond`.
    private static var debord: CGFloat { (Jetons.hauteurControle - Jetons.diametreRond) / 2 }

    private var presse: Bool { actif && (impose?.presse ?? appuye) }
    private var survole: Bool { actif && (impose?.survole ?? survoleALaSouris) }

    var body: some View {
        let halo = diametre + 2 * Self.debord
        dessin(survole, presse)
            .background {
                if survole || presse {
                    Circle().fill(c.rvb(presse ? .voileDePression : .voileDeSurvol).couleur).frame(width: halo, height: halo)
                }
            }
            .anneauDeFocus(Circle(), visible: actif && (impose?.focus ?? focalise))
            .contentShape(.circle)
            .scaleEffect(presse ? Jetons.echellePressee : 1)
            .compositingGroup()
            .opacity(actif ? 1 : Jetons.opaciteDesactive)
            .onHover { survoleALaSouris = $0 }
            .curseurDeClic(actif)
            .animation(Jetons.courbeStandard.animation(Jetons.dureeRapide), value: [cochee, survole, presse])
    }
}

// MARK: - La case d'une tâche

/// La case ronde d'une tâche (`.rond`), le dessin seul : un rond de `diametre-rond` (`diametre-mini`
/// en mini) au trait d'`encre-3`, pointillé pour ce qui ne se compte pas ; cochée, pleine `accent` et
/// la coche. Inerte (un pas fait, un calage) : ce qui se coche passe par `.caseDeTache`.
public struct CaseDeTache: View {
    public let cochee: Bool
    public var pointillee = false
    public var mini = false
    fileprivate var survolee = false
    fileprivate var pressee = false
    @Environment(\.couleursSynseria) private var c

    public init(cochee: Bool, pointillee: Bool = false, mini: Bool = false) {
        self.cochee = cochee
        self.pointillee = pointillee
        self.mini = mini
    }

    /// Le trait du rond (`.rond` : 2 px) ; le pointillé, son pas (le masque de `.rond.pt`).
    public static let trait: CGFloat = 2
    public static let pas: [CGFloat] = [2, 4]
    public var diametre: CGFloat { mini ? Jetons.diametreMini : Jetons.diametreRond }

    public var body: some View {
        let reagit = survolee || pressee
        let plein = pressee ? c.accentPresse : survolee ? c.accentSurvol : c.accent
        let bord = cochee ? plein : reagit ? c.encre2 : c.encre3
        ZStack {
            // Non cochée, rien dedans : le halo du bouton, dessous, en fait un seul disque.
            Circle().fill((cochee ? plein : c.encre.voile(0)).couleur)
            if cochee {
                // La coche de `.rond.ok svg` : `diametre-mini`, le tiers de moins en mini (8 sur 12).
                let coche = mini ? Jetons.diametreMini * 2 / 3 : Jetons.diametreMini
                Coche().fill(c.texteSurAccent.couleur).frame(width: coche, height: coche)
            } else {
                Circle().strokeBorder(bord.couleur, style: StrokeStyle(lineWidth: Self.trait, dash: pointillee ? Self.pas : []))
            }
        }
        .frame(width: diametre, height: diametre)
    }
}

/// La case d'une tâche qui se coche : elle réagit comme toute case ronde (`ReactionDeCase`).
/// L'étiquette du bouton n'est pas dessinée : `Button(action:) { EmptyView() }`.
public struct BoutonDeCase: ButtonStyle {
    public let cochee: Bool
    public var pointillee = false
    public var mini = false

    public init(cochee: Bool, pointillee: Bool = false, mini: Bool = false) {
        self.cochee = cochee
        self.pointillee = pointillee
        self.mini = mini
    }

    public func makeBody(configuration: Configuration) -> some View {
        let dessin = CaseDeTache(cochee: cochee, pointillee: pointillee, mini: mini)
        return ReactionDeCase(diametre: dessin.diametre, cochee: cochee, appuye: configuration.isPressed) { survole, presse in
            var reagit = dessin
            reagit.survolee = survole
            reagit.pressee = presse
            return reagit
        }
    }
}

extension ButtonStyle where Self == BoutonDeCase {
    public static func caseDeTache(cochee: Bool, pointillee: Bool = false, mini: Bool = false) -> BoutonDeCase {
        BoutonDeCase(cochee: cochee, pointillee: pointillee, mini: mini)
    }
}

// MARK: - Les puces

/// Des puces qui passent à la ligne quand la rangée est pleine (les filtres d'une palette, un
/// tiroir). Le calcul des places est pur (`placer`) : la mise en page n'en est que l'application.
public struct RangeeDePuces: Layout {
    public var espacement: CGFloat = Jetons.espace2
    public var interligne: CGFloat = Jetons.espace2

    public init(espacement: CGFloat = Jetons.espace2, interligne: CGFloat = Jetons.espace2) {
        self.espacement = espacement
        self.interligne = interligne
    }

    public struct Placement: Equatable {
        public var origines: [CGPoint]
        public var taille: CGSize

        public init(origines: [CGPoint], taille: CGSize) {
            self.origines = origines
            self.taille = taille
        }
    }

    /// Chaque puce à la suite de la précédente ; celle qui dépasserait `largeur` ouvre une ligne (une
    /// puce plus large que la ligne y tient seule). Les puces d'une ligne sont centrées sur sa hauteur.
    public static func placer(_ tailles: [CGSize], largeur: CGFloat, espacement: CGFloat, interligne: CGFloat) -> Placement {
        var lignes: [[Int]] = []
        var x: CGFloat = 0
        for (i, taille) in tailles.enumerated() {
            if lignes.isEmpty || (x > 0 && x + taille.width > largeur + 0.5) {
                lignes.append([])
                x = 0
            }
            lignes[lignes.count - 1].append(i)
            x += taille.width + espacement
        }
        var origines = Array(repeating: CGPoint.zero, count: tailles.count)
        var y: CGFloat = 0
        var largeurUtile: CGFloat = 0
        for ligne in lignes {
            let hauteur = ligne.map { tailles[$0].height }.max() ?? 0
            var x: CGFloat = 0
            for i in ligne {
                origines[i] = CGPoint(x: x, y: y + (hauteur - tailles[i].height) / 2)
                x += tailles[i].width + espacement
            }
            largeurUtile = max(largeurUtile, x - espacement)
            y += hauteur + interligne
        }
        return Placement(origines: origines, taille: CGSize(width: largeurUtile, height: lignes.isEmpty ? 0 : y - interligne))
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        let tailles = subviews.map { $0.sizeThatFits(.unspecified) }
        return Self.placer(tailles, largeur: proposal.width ?? .infinity, espacement: espacement, interligne: interligne).taille
    }

    public func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        let tailles = subviews.map { $0.sizeThatFits(.unspecified) }
        let placement = Self.placer(tailles, largeur: bounds.width, espacement: espacement, interligne: interligne)
        for (vue, (origine, taille)) in zip(subviews, zip(placement.origines, tailles)) {
            vue.place(at: CGPoint(x: bounds.minX + origine.x, y: bounds.minY + origine.y), proposal: ProposedViewSize(taille))
        }
    }
}

/// Une puce (`.puce`) : un filtre, une capsule discrète en méta. Choisie, le fond du choix et une
/// coche, sans liseré ; désignée au clavier, le seul liseré de la rangée — dans la capsule, pas
/// autour, la rangée garde son air.
public struct Puce: View {
    public let libelle: String
    public var symbole: String?
    public var choisie = false
    /// Celle que les flèches désignent : Espace la prend.
    public var auClavier = false

    public init(libelle: String, symbole: String? = nil, choisie: Bool = false, auClavier: Bool = false) {
        self.libelle = libelle
        self.symbole = symbole
        self.choisie = choisie
        self.auClavier = auClavier
    }
    @Environment(\.couleursSynseria) private var c

    public var body: some View {
        HStack(spacing: Jetons.espace1) {
            if choisie { Image(systemName: "checkmark").imageScale(.small) }
            if let symbole { Image(systemName: symbole).imageScale(.small) }
            Text(libelle).lineLimit(1)
        }
        .font(Jetons.typoMeta.font)
        .foregroundStyle((choisie ? c.encre : c.encre2).couleur)
        .padding(.horizontal, Jetons.espace2)
        .padding(.vertical, Jetons.espace1)
        .background((choisie ? c.selection : c.survol).couleur, in: .capsule)
        .overlay { if auClavier { Capsule().strokeBorder(c.accent.couleur, lineWidth: Jetons.epaisseurFocus) } }
        .contentShape(.capsule)
        .curseurDeClic(true)
    }
}

// MARK: - La barre des onglets de réglages

/// Les onglets d'une fenêtre de réglages (`.stab`) : l'icône et le nom en micro dessous, sans cadre,
/// le choisi sur le fond du choix et l'accent en texte. Pas de titre de page : les onglets disent où
/// l'on est. Une seule rangée, sans filet : la fenêtre ne montre pas d'où vient un onglet (l'app ou
/// la trousse), seulement où l'on va ; un seul arrêt de Tab, ←→ passent d'un onglet au suivant.
///
/// Dans la fenêtre commune, cette barre est dans l'en-tête (`EnTeteDesReglages`, `.sw .bar`) : la
/// fenêtre en `fullSizeContentView` + `titlebarAppearsTransparent`, titre caché, l'en-tête ancré au
/// sommet du contenu, d'un bord à l'autre, en ignorant la safe-area du titre — jamais poussé sous
/// la rangée des feux. Règle complète : « La fenêtre Réglages (.sw) monte sous la barre de titre »,
/// section 7 de la référence.
public struct BarreDesOnglets<Valeur: Hashable>: View {
    public struct Onglet {
        public let valeur: Valeur
        public let libelle: String
        public let symbole: String

        public init(valeur: Valeur, libelle: String, symbole: String) {
            self.valeur = valeur
            self.libelle = libelle
            self.symbole = symbole
        }
    }

    public let onglets: [Onglet]
    @Binding public var selection: Valeur

    public init(onglets: [Onglet], selection: Binding<Valeur>) {
        self.onglets = onglets
        self._selection = selection
    }

    public var body: some View {
        HStack(spacing: Jetons.espace1) {
            ForEach(onglets, id: \.valeur) { onglet in
                BoutonDOnglet(onglet: onglet, choisi: onglet.valeur == selection) { selection = onglet.valeur }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        // `.sw .bar` : le haut à hauteur des boutons de la fenêtre.
        .padding(.top, Jetons.espace3)
        .padding(.bottom, Jetons.espace2)
        .frame(maxWidth: .infinity)
        .focusable(interactions: .activate)
        .focusEffectDisabled()
        .onKeyPress(.leftArrow) { deplacer(-1) }
        .onKeyPress(.rightArrow) { deplacer(1) }
    }

    private func deplacer(_ pas: Int) -> KeyPress.Result {
        guard let rang = onglets.firstIndex(where: { $0.valeur == selection }), onglets.indices.contains(rang + pas) else { return .handled }
        selection = onglets[rang + pas].valeur
        return .handled
    }

    private struct BoutonDOnglet: View {
        let onglet: Onglet
        let choisi: Bool
        let choisir: () -> Void
        @State private var survole = false
        @Environment(\.couleursSynseria) private var c

        var body: some View {
            Button(action: choisir) {
                // La moitié de `largeur-nav`, l'icône sur `espace-5`, le nom en micro.
                VStack(spacing: Jetons.espace1) {
                    Image(systemName: onglet.symbole)
                        .font(.system(size: Jetons.espace5 * 3 / 4))
                        .frame(height: Jetons.espace5)
                    Text(onglet.libelle).font(Jetons.typoMicro.font).lineLimit(1).fixedSize()
                }
                .foregroundStyle((choisi ? c.accentTexte : c.encre2).couleur)
                .padding([.horizontal, .top], Jetons.espace1)
                .padding(.bottom, Jetons.espace2)
                .frame(width: Jetons.largeurNav / 2)
                .background((choisi ? c.selection : survole ? c.survol : c.survol.voile(0)).couleur,
                            in: .rect(cornerRadius: Jetons.rayon2, style: .circular))
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .focusable(false)
            .onHover { survole = $0 }
            .curseurDeClic(true)
            .accessibilityLabel(onglet.libelle)
            .accessibilityAddTraits(choisi ? [.isButton, .isSelected] : .isButton)
        }
    }
}
