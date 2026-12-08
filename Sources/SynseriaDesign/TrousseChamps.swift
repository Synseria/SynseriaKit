// Engendré par Synseria-Design — jamais édité à la main : https://github.com/Synseria/SynseriaKit
import SwiftUI

// Les champs de la trousse : le cadre (`.f`), le champ à suggestions, le sélecteur en liste et leur
// hôte. L'enregistreur de raccourci vit dans `Raccourcis.swift`.

// MARK: - Les suggestions

/// Une proposition d'un champ à suggestions ou d'un sélecteur : la valeur retenue, ce qui s'en lit,
/// son groupe — la liste range les propositions d'un même groupe ensemble, sous son titre —, son
/// symbole (SF Symbol), montré devant le libellé, et ses étiquettes (un usage, une famille), en
/// badges au bout de sa rangée : le champ à suggestions en fait des puces qui filtrent.
public struct Proposition<Valeur: Hashable>: Hashable {
    public var valeur: Valeur
    public var libelle: String
    public var groupe: String?
    public var symbole: String?
    public var etiquettes: [String]

    public init(valeur: Valeur, libelle: String, groupe: String? = nil, symbole: String? = nil, etiquettes: [String] = []) {
        self.valeur = valeur
        self.libelle = libelle
        self.groupe = groupe
        self.symbole = symbole
        self.etiquettes = etiquettes
    }
}

extension Proposition: Sendable where Valeur: Sendable {}

/// Le filtrage, le parcours et la place de la liste : des fonctions pures, la seule source de ce
/// que font le champ à suggestions et le sélecteur.
public enum Suggestions {
    /// Une proposition gardée par le filtre, et où la saisie s'y lit (nil : rien de tapé).
    public struct Trouvee<Valeur: Hashable>: Hashable {
        public let proposition: Proposition<Valeur>
        public let plage: Range<String.Index>?

        public init(proposition: Proposition<Valeur>, plage: Range<String.Index>?) {
            self.proposition = proposition
            self.plage = plage
        }
    }

    /// Sans casse ni accents : « eleve » trouve « Élevé ».
    public static let pliage: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]

    /// Les propositions dont le libellé contient la saisie, groupe par groupe (dans l'ordre où ils
    /// paraissent, chacun d'un seul tenant ; un groupe que le filtre vide disparaît) ; dans un
    /// groupe, celles qui commencent par la saisie passent devant, chaque part dans son ordre.
    /// Rien de tapé : toutes, groupées. `etiquette` ne garde que celles qui la portent.
    public static func filtrer<Valeur>(_ propositions: [Proposition<Valeur>], par saisie: String,
                                       etiquette: String? = nil) -> [Trouvee<Valeur>] {
        let cherche = saisie.trimmingCharacters(in: .whitespaces)
        var groupes: [String?] = []
        var parGroupe: [String?: [Proposition<Valeur>]] = [:]
        for proposition in propositions where etiquette.map(proposition.etiquettes.contains) ?? true {
            if parGroupe[proposition.groupe] == nil { groupes.append(proposition.groupe) }
            parGroupe[proposition.groupe, default: []].append(proposition)
        }
        return groupes.flatMap { groupe -> [Trouvee<Valeur>] in
            let membres = parGroupe[groupe] ?? []
            guard !cherche.isEmpty else { return membres.map { Trouvee(proposition: $0, plage: nil) } }
            let trouvees = membres.compactMap { proposition in
                proposition.libelle.range(of: cherche, options: pliage).map { Trouvee(proposition: proposition, plage: $0) }
            }
            let enTete = { (trouvee: Trouvee<Valeur>) in trouvee.plage?.lowerBound == trouvee.proposition.libelle.startIndex }
            return trouvees.filter(enTete) + trouvees.filter { !enTete($0) }
        }
    }

    /// Les étiquettes qui filtrent, dans l'ordre où elles paraissent : celle que portent toutes les
    /// propositions ne filtrerait rien.
    public static func etiquettes<Valeur>(de propositions: [Proposition<Valeur>]) -> [String] {
        var vues: [String] = []
        for etiquette in propositions.flatMap(\.etiquettes) where !vues.contains(etiquette) { vues.append(etiquette) }
        return vues.filter { etiquette in !propositions.allSatisfy { $0.etiquettes.contains(etiquette) } }
    }

    /// La première rangée dont le libellé commence par `frappe`, sans casse ni accents.
    public static func premiere<Valeur>(commencantPar frappe: String, dans trouvees: [Trouvee<Valeur>]) -> Int? {
        guard !frappe.isEmpty else { return nil }
        return trouvees.firstIndex { $0.proposition.libelle.range(of: frappe, options: pliage.union(.anchored)) != nil }
    }

    /// Le titre à poser avant la rangée `index` : celui de son groupe quand il en change.
    public static func titre<Valeur>(avant index: Int, dans trouvees: [Trouvee<Valeur>]) -> String? {
        guard let groupe = trouvees[index].proposition.groupe else { return nil }
        return index == 0 || trouvees[index - 1].proposition.groupe != groupe ? groupe : nil
    }

    /// La rangée surlignée après ↓ (`pas` 1) ou ↑ (-1) : depuis rien, la première ou la dernière ;
    /// arrêtée aux bords.
    public static func voisine(de index: Int?, pas: Int, parmi compte: Int) -> Int? {
        guard compte > 0 else { return nil }
        guard let index else { return pas > 0 ? 0 : compte - 1 }
        return min(max(index + pas, 0), compte - 1)
    }

    /// Où se pose la liste : sous le champ, au-dessus seulement si elle manque de place dessous et en
    /// a dessus, jamais sur lui ; à la largeur de son `contenu` (rien de tronqué), jamais moins que
    /// le champ, bornée par la seule racine (à `espace-2` de ses bords). Calée sur le bord gauche du
    /// champ ; trop large pour tenir à sa droite, elle glisse vers la gauche. Plus large que la
    /// racine, un libellé passe à la ligne.
    public static func cadreDeLaListe(sous champ: CGRect, contenu: CGFloat, hauteur: CGFloat, dans racine: CGSize) -> CGRect {
        let dessous = champ.maxY + Jetons.espace1, dessus = champ.minY - Jetons.espace1 - hauteur
        let y = dessous + hauteur > racine.height && dessus >= 0 ? dessus : dessous
        // Arrondie au point supérieur : un demi-point de moins que la mesure recoupe un libellé.
        let largeur = max(champ.width, min(contenu.rounded(.up), racine.width - 2 * Jetons.espace2))
        // Le bord droit : celui de la racine à `espace-2`, ou celui du champ s'il va plus loin.
        let droite = max(racine.width - Jetons.espace2, champ.maxX)
        let x = max(min(champ.minX, droite - largeur), min(champ.minX, Jetons.espace2))
        return CGRect(x: x, y: y, width: largeur, height: hauteur)
    }

    /// Une saisie validée (⏎ sans rangée surlignée, champ quitté) : la valeur de la proposition qui
    /// porte ce libellé, sans casse ni accents ; sinon le texte lui-même.
    public static func retenue(de saisie: String, parmi propositions: [Proposition<String>]) -> String {
        let texte = saisie.trimmingCharacters(in: .whitespaces)
        return propositions.first { $0.libelle.compare(texte, options: pliage) == .orderedSame }?.valeur ?? texte
    }
}

extension Suggestions.Trouvee: Sendable where Valeur: Sendable {}

// MARK: - Le champ à suggestions

/// Ce qu'un champ à suggestions garde entre deux gestes, hors de la valeur engagée (sa liaison) :
/// le texte du champ, la liste ouverte ou non, la rangée surlignée, l'étiquette qui filtre (sa puce
/// prise ; gardée liste fermée).
public struct EtatDeSaisie: Hashable, Sendable {
    public var texte = ""
    public var ouverte = false
    public var surlignee: Int?
    public var etiquette: String?

    public init(texte: String = "", ouverte: Bool = false, surlignee: Int? = nil, etiquette: String? = nil) {
        self.texte = texte
        self.ouverte = ouverte
        self.surlignee = surlignee
        self.etiquette = etiquette
    }
}

/// La conduite d'un champ à suggestions, en fonctions pures sur `EtatDeSaisie` : celle d'une
/// combobox, où toute saisie vaut (un serveur n'annonce pas tout ce qu'il sert). Le filtre n'est
/// jamais retenu, il se déduit — le texte tapé quand il n'est pas celui de la valeur engagée, sinon
/// rien : ouvrir un champ qui montre sa valeur donne toute la liste. La saisie ne s'engage qu'à la
/// validation (⏎, le champ quitté).
public struct ConduiteDesSuggestions {
    public let propositions: [Proposition<String>]
    /// La valeur engagée.
    public let engagee: String

    public init(propositions: [Proposition<String>], engagee: String) {
        self.propositions = propositions
        self.engagee = engagee
    }

    /// Ce que le champ montre de `valeur` : le libellé de sa proposition, sinon le texte lui-même.
    public func libelle(de valeur: String) -> String {
        propositions.first { $0.valeur == valeur }?.libelle ?? valeur
    }

    public var libelleEngage: String { libelle(de: engagee) }

    /// Ce qui filtre la liste : rien tant que le texte est celui de la valeur engagée, ou vide.
    public func filtre(_ etat: EtatDeSaisie) -> String {
        let texte = etat.texte.trimmingCharacters(in: .whitespaces)
        return texte == libelleEngage.trimmingCharacters(in: .whitespaces) ? "" : texte
    }

    /// Les puces en tête de liste (`Suggestions.etiquettes`).
    public var etiquettes: [String] { Suggestions.etiquettes(de: propositions) }

    /// L'étiquette qui filtre : celle de la puce prise, si les propositions la portent encore.
    public func etiquette(_ etat: EtatDeSaisie) -> String? {
        etat.etiquette.flatMap { etiquettes.contains($0) ? $0 : nil }
    }

    public func trouvees(_ etat: EtatDeSaisie) -> [Suggestions.Trouvee<String>] {
        Suggestions.filtrer(propositions, par: filtre(etat), etiquette: etiquette(etat))
    }

    /// Une puce : son étiquette filtre, ou ne filtre plus si c'était elle ; la liste reste ouverte,
    /// rien de surligné. La saisie n'en dépend pas : toute saisie vaut, filtrée ou non.
    public func filtrer(par etiquette: String, _ etat: inout EtatDeSaisie) {
        etat.etiquette = self.etiquette(etat) == etiquette ? nil : etiquette
        etat.ouverte = true
        etat.surlignee = nil
    }

    /// Une saisie en cours — la liste ouverte, ou un texte qui n'est pas celui de la valeur engagée :
    /// ⏎ et ⎋ sont au champ, pas aux boutons de la feuille (« Enregistrer » prendrait l'ancienne valeur).
    public func enCours(_ etat: EtatDeSaisie) -> Bool {
        etat.ouverte || etat.texte != libelleEngage
    }

    /// Le texte du champ suit la valeur engagée, sauf pendant une saisie.
    public func suivre(_ etat: inout EtatDeSaisie, focalise: Bool) {
        if !focalise { etat.texte = libelleEngage }
    }

    /// Clic, chevron : la liste, la valeur engagée cochée et montrée, rien de surligné. Au clavier
    /// (↓ ↑), la valeur engagée surlignée, sinon la première ou la dernière rangée.
    public func ouvrir(_ etat: inout EtatDeSaisie, auClavier pas: Int? = nil) {
        etat.ouverte = true
        let rang = trouvees(etat).firstIndex { $0.proposition.valeur == engagee }
        etat.surlignee = pas.flatMap { pas in rang ?? Suggestions.voisine(de: nil, pas: pas, parmi: trouvees(etat).count) }
    }

    public func fermer(_ etat: inout EtatDeSaisie) {
        etat.ouverte = false
        etat.surlignee = nil
    }

    /// Une frappe : la liste s'ouvre, filtrée, rien de surligné (⏎ garde le texte tapé). Le même
    /// texte (le champ qui le renvoie en prenant le focus) ne change rien.
    public func taper(_ texte: String, _ etat: inout EtatDeSaisie) {
        guard texte != etat.texte else { return }
        etat.texte = texte
        etat.ouverte = true
        etat.surlignee = nil
    }

    /// ↓ (`pas` 1) ou ↑ (-1) : ouvre la liste fermée, sinon déplace le surlignage.
    public func parcourir(_ pas: Int, _ etat: inout EtatDeSaisie) {
        guard etat.ouverte else { return ouvrir(&etat, auClavier: pas) }
        etat.surlignee = Suggestions.voisine(de: etat.surlignee, pas: pas, parmi: trouvees(etat).count)
    }

    /// Une rangée choisie (clic, ⏎ sur la surlignée) : sa valeur, à engager.
    public func choisir(_ proposition: Proposition<String>, _ etat: inout EtatDeSaisie) -> String {
        etat.texte = proposition.libelle
        fermer(&etat)
        return proposition.valeur
    }

    /// ⏎ : la rangée surlignée, sinon la saisie validée ; nil : rien à engager.
    public func entrer(_ etat: inout EtatDeSaisie) -> String? {
        let trouvees = trouvees(etat)
        if etat.ouverte, let index = etat.surlignee, trouvees.indices.contains(index) {
            return choisir(trouvees[index].proposition, &etat)
        }
        return quitter(&etat)
    }

    /// Le champ quitté : la saisie validée ; nil si elle ne change rien.
    public func quitter(_ etat: inout EtatDeSaisie) -> String? {
        fermer(&etat)
        // Le texte de la valeur engagée (un champ traversé) : rien à juger, ni à réécrire.
        guard etat.texte != libelleEngage else { return nil }
        let valeur = Suggestions.retenue(de: etat.texte, parmi: propositions)
        etat.texte = libelle(de: valeur)
        return valeur == engagee ? nil : valeur
    }

    /// ⎋ : ferme la liste ; fermée, rend la dernière valeur. Faux : rien à faire, la touche passe.
    public func echapper(_ etat: inout EtatDeSaisie) -> Bool {
        if etat.ouverte {
            fermer(&etat)
            return true
        }
        guard etat.texte != libelleEngage else { return false }
        etat.texte = libelleEngage
        return true
    }
}

extension View {
    /// Le cadre du champ de la trousse (`.f`) : la fenêtre, son filet, `rayon-2` ; l'encre mêlée au
    /// filet au survol, l'accent et son anneau au focus, `danger` en erreur. `compact` : de
    /// `hauteur-controle`, pour une rangée serrée ; sinon de `hauteur-rangee`. Focalisé, un clic
    /// ailleurs rend le focus (`quitteAuClicAilleurs`).
    public func cadreDeChamp(focalise: Bool, erreur: Bool = false, compact: Bool = false) -> some View {
        modifier(CadreDeChamp(focalise: focalise, erreur: erreur, compact: compact))
    }
}

private struct CadreDeChamp: ViewModifier {
    let focalise: Bool
    let erreur: Bool
    let compact: Bool
    @Environment(\.isEnabled) private var actif
    @Environment(\.etatImpose) private var impose
    @Environment(\.couleursSynseria) private var c
    @State private var survoleALaSouris = false

    func body(content: Content) -> some View {
        let forme = RoundedRectangle(cornerRadius: Jetons.rayon2, style: .circular)
        // Grisé, rien ne réagit (`pointer-events:none`).
        let focus = actif && (impose?.focus ?? focalise)
        let survole = actif && (impose?.survole ?? survoleALaSouris)
        let bord = erreur ? c.danger : focus ? c.accent
            : survole ? Jetons.Octets.melange(Jetons.Octets(c.filet.hex), Jetons.Octets(c.encre.hex), Jetons.filetSurvol).rvb : c.filet
        return content
            // Le filet compte dans la largeur (`.f` : bordure, puis padding).
            .padding(.horizontal, Jetons.espace3 + Jetons.epaisseurFilet)
            .frame(height: compact ? Jetons.hauteurControle : Jetons.hauteurRangee)
            .background(c.fondFenetre.couleur, in: forme)
            .overlay { forme.strokeBorder(bord.couleur, lineWidth: Jetons.epaisseurFilet) }
            // L'anneau colle au filet (`outline-offset:0`), celui du système est retiré.
            .overlay {
                if focus {
                    forme.inset(by: -Jetons.epaisseurFocus).strokeBorder(bord.couleur, lineWidth: Jetons.epaisseurFocus)
                }
            }
            .focusEffectDisabled()
            // Le grisé d'un tout, comme `opacity` en CSS : sans groupe, chaque couche pâlit sur l'autre.
            .compositingGroup()
            .opacity(actif ? 1 : Jetons.opaciteDesactive)
            .onHover { survoleALaSouris = $0 }
            .animation(Jetons.courbeStandard.animation(Jetons.dureeRapide), value: bord)
            .quitteAuClicAilleurs(focalise && actif)
    }
}

/// Le champ à suggestions de la trousse (`.cbx`), une combobox : le champ (`.f`) et, sous lui, en
/// carte (`.flot.mnu`), les propositions, aussi large que leurs libellés et leurs badges dans la
/// place de l'hôte (`cadreDeLaListe`) : un nom ne se coupe jamais. Toute
/// saisie vaut : la liste ne fait que proposer. Un clic, le chevron ou ↓ ouvrent la liste entière,
/// la valeur engagée cochée ; la frappe la filtre, la saisie mise en valeur ; ↑↓ parcourent, ⏎
/// choisit, ⎋ ferme ; un clic ailleurs ferme, engage et rend le focus. Des propositions étiquetées
/// (`Proposition.etiquettes`) mettent en tête une puce par étiquette, qui filtre avec la frappe ;
/// la saisie reste libre. La conduite est celle de
/// `ConduiteDesSuggestions`. La liste s'ouvre dans l'hôte de la racine (`hoteDesSuggestions`) : une
/// carte ou une section qui rogne son contenu ne la coupe pas, et le champ garde ses dimensions.
/// Une liste fermée, où seule une option vaut : `SelecteurEnListe`.
public struct ChampASuggestions: View {
    public let titre: String
    @Binding public var texte: String
    public let propositions: [Proposition<String>]
    public var invite: String?
    /// La liste attendue : le serveur n'a pas encore répondu.
    public var chargement = false
    /// Ce que dit la liste vide.
    public let vide: String
    public var compact = false

    @State private var etat = EtatDeSaisie()
    /// Le dernier clic dans le champ vient d'ouvrir la liste : le chevron qu'il touche ne la referme pas.
    @State private var ouverteAuClic = false
    @State private var selectionDuTexte: TextSelection?
    @FocusState private var focalise: Bool
    @Environment(\.isEnabled) private var actif
    @Environment(\.saisieImposee) private var saisieImposee
    @Environment(\.hoteDesSuggestions) private var hote
    @Environment(\.couleursSynseria) private var c

    /// Un nom à écrire ou à prendre dans la liste.
    public init(_ titre: String, texte: Binding<String>, propositions: [String], invite: String? = nil, chargement: Bool = false,
         vide: String, compact: Bool = false) {
        self.init(titre, texte: texte, propositions: propositions.map { Proposition(valeur: $0, libelle: $0) }, invite: invite,
                  chargement: chargement, vide: vide, compact: compact)
    }

    /// Le même, des propositions dont le libellé n'est pas le nom (« Comme … » pour le nom vide).
    public init(_ titre: String, texte: Binding<String>, propositions: [Proposition<String>], invite: String? = nil,
         chargement: Bool = false, vide: String, compact: Bool = false) {
        (self.titre, _texte, self.propositions, self.invite, self.chargement) = (titre, texte, propositions, invite, chargement)
        (self.vide, self.compact) = (vide, compact)
    }

    private var conduite: ConduiteDesSuggestions { ConduiteDesSuggestions(propositions: propositions, engagee: texte) }
    /// Ce qui se voit : une saisie imposée (une capture, la page de référence) ouvre la liste.
    private var vu: EtatDeSaisie { saisieImposee.map { EtatDeSaisie(texte: $0, ouverte: true, etiquette: etat.etiquette) } ?? etat }
    private var estOuverte: Bool { actif && vu.ouverte }

    public var body: some View {
        let liste = estOuverte ? AnyView(listeOuverte) : nil
        let hauteur = ListeDeSuggestions<String>.hauteur(pour: conduite.trouvees(vu), etiquettes: !conduite.etiquettes.isEmpty)
        // Un clic ailleurs, la liste ouverte : la saisie s'engage et le champ rend le focus.
        let fermer: @MainActor () -> Void = {
            quitter()
            focalise = false
        }
        champ
            .anchorPreference(key: CleDeLaListeOuverte.self, value: .bounds) { ancre in
                hote ? liste.map { ListeOuverte(ancre: ancre, hauteur: hauteur, contenu: $0, fermer: fermer) } : nil
            }
            // Sans hôte, la liste s'ouvre sous le champ, rognée par ce qui le contient.
            .overlay(alignment: .topLeading) {
                if !hote, let liste { PoseDeLaListe(champ: nil, hauteur: hauteur) { liste } }
            }
            .zIndex(estOuverte ? 1 : 0)
            .onAppear { conduite.suivre(&etat, focalise: false) }
            .onChange(of: conduite.libelleEngage) { conduite.suivre(&etat, focalise: focalise) }
            // Au clavier, tout le texte se sélectionne : on tape par-dessus la valeur montrée.
            .onChange(of: focalise) { _, oui in
                if oui { selectionDuTexte = TextSelection(range: etat.texte.startIndex ..< etat.texte.endIndex) } else { quitter() }
            }
            // L'onglet ou la fenêtre quittés pendant une saisie : elle s'engage quand même.
            .onDisappear(perform: quitter)
            // ↑↓ laissent VoiceOver dans le champ : la rangée surlignée se dit.
            .onChange(of: etat.surlignee) { _, index in
                let trouvees = conduite.trouvees(etat)
                guard focalise, let index, trouvees.indices.contains(index) else { return }
                AccessibilityNotification.Announcement(trouvees[index].proposition.libelle).post()
            }
    }

    private var champ: some View {
        HStack(spacing: Jetons.espace2) {
            TextField(titre, text: Binding(get: { vu.texte }, set: { conduite.taper($0, &etat) }), selection: $selectionDuTexte,
                      prompt: invite.map { Text($0).foregroundStyle(c.encre3.couleur) })
                .textFieldStyle(.plain)
                // Le titre ne sert qu'à l'accessibilité : un `Form` le poserait dans le champ et
                // alignerait la saisie à droite.
                .labelsHidden()
                .multilineTextAlignment(.leading)
                .font(Jetons.typoCorps.font)
                .foregroundStyle(c.encre.couleur)
                .lineLimit(1)
                .focused($focalise)
                .onKeyPress(.downArrow) { conduite.parcourir(1, &etat); return .handled }
                .onKeyPress(.upArrow) { conduite.parcourir(-1, &etat); return .handled }
                .onKeyPress(.escape) { conduite.echapper(&etat) ? .handled : .ignored }
                .onKeyPress(.return) { entrer(); return .handled }
                .ouvreSonMenu(basculer)
            Button(action: basculer) {
                Image(systemName: "chevron.down")
                    .font(.system(size: Jetons.diametreMini))
                    .foregroundStyle(c.encre2.couleur)
                    .frame(width: Jetons.tailleIcone, height: Jetons.tailleIcone)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .focusable(false)
            .curseurDeClic(actif)
            // Le champ porte le titre et ouvre sa liste (`showMenu`) : le chevron ne se lit pas deux fois.
            .accessibilityHidden(true)
        }
        .cadreDeChamp(focalise: focalise || saisieImposee != nil, compact: compact)
        // Une valeur plus longue que le champ (un nom de modèle) se lit entière au survol.
        .help(conduite.libelleEngage)
        #if os(macOS)
        .background(PriseDeLaListe(touches: actif && focalise && conduite.enCours(etat), ouverte: estOuverte,
                                   clic: cliquer, ailleurs: quitter, replier: { conduite.fermer(&etat) },
                                   touche: PriseDeLaListe.rendreAuChamp))
        #else
        .simultaneousGesture(TapGesture().onEnded(cliquer))
        #endif
    }

    private var listeOuverte: some View {
        ListeDeSuggestions(trouvees: conduite.trouvees(vu), propositions: propositions, choisie: texte, surlignee: vu.surlignee,
                           chargement: chargement, vide: vide, etiquettes: conduite.etiquettes, etiquette: conduite.etiquette(vu),
                           surligner: { etat.surlignee = $0 }, filtrer: { conduite.filtrer(par: $0, &etat) }, choisir: choisir)
    }

    /// Un clic dans le champ (le texte ou le chevron) : la liste fermée s'ouvre.
    private func cliquer() {
        ouverteAuClic = actif && !etat.ouverte
        if ouverteAuClic { conduite.ouvrir(&etat) }
    }

    private func basculer() {
        defer { ouverteAuClic = false }
        focalise = true
        guard !ouverteAuClic else { return }
        if etat.ouverte { conduite.fermer(&etat) } else { conduite.ouvrir(&etat) }
    }

    private func choisir(_ proposition: Proposition<String>) {
        engager(conduite.choisir(proposition, &etat))
    }

    private func entrer() { engager(conduite.entrer(&etat)) }

    private func quitter() { engager(conduite.quitter(&etat)) }

    private func engager(_ retenue: String?) {
        if let retenue, retenue != texte { texte = retenue }
    }
}

private extension View {
    /// VoiceOver ouvre la liste par l'action « Afficher le menu » du champ (macOS seulement).
    func ouvreSonMenu(_ ouvrir: @escaping () -> Void) -> some View {
        #if os(macOS)
        accessibilityAction(.showMenu, ouvrir)
        #else
        self
        #endif
    }
}

// MARK: - Le sélecteur en liste

/// Ce qu'un sélecteur garde entre deux gestes : la liste ouverte ou non, la rangée surlignée, la
/// recherche (une liste de plus de huit options) et la frappe qui saute à une option (les autres),
/// avec l'instant de sa dernière touche.
public struct EtatDuSelecteur: Hashable, Sendable {
    public var ouverte = false
    public var surlignee: Int?
    public var recherche = ""
    public var frappe = ""
    public var derniereFrappe: TimeInterval = 0

    public init(ouverte: Bool = false, surlignee: Int? = nil, recherche: String = "", frappe: String = "", derniereFrappe: TimeInterval = 0) {
        self.ouverte = ouverte
        self.surlignee = surlignee
        self.recherche = recherche
        self.frappe = frappe
        self.derniereFrappe = derniereFrappe
    }
}

/// Ce que devient une touche, le sélecteur au clavier ; nil : elle passe.
public enum GesteDuSelecteur: Hashable, Sendable {
    case parcourir(Int)
    case entrer
    case espace
    case echapper
    case effacer
    /// ⇥ ou ⇧⇥, la liste ouverte : elle se ferme, le focus passe.
    case tabuler
    case taper(String)
}

/// La conduite d'un sélecteur, en fonctions pures sur `EtatDuSelecteur` : celle d'un menu
/// local du système. Seule une option se choisit — rien d'autre ne peut s'engager, il n'y a pas
/// d'état invalide. Clic, espace ou ↓ ouvrent ; ↑↓ parcourent ; ⏎ choisit, ⎋ ferme ; fermée, ⏎ et ⎋
/// passent (le bouton par défaut d'une feuille, son annulation), comme pour un menu local. La frappe
/// filtre une liste de plus de huit options, dans une recherche en tête de liste ; une liste plus
/// courte se voit entière, la frappe y saute à l'option qui commence par ses lettres.
public struct ConduiteDuSelecteur<Valeur: Hashable> {
    public let propositions: [Proposition<Valeur>]
    /// La valeur engagée.
    public let engagee: Valeur
    /// Faux : jamais de recherche (des symboles seuls : leurs libellés ne se voient pas).
    public var recherchable = true

    public init(propositions: [Proposition<Valeur>], engagee: Valeur, recherchable: Bool = true) {
        self.propositions = propositions
        self.engagee = engagee
        self.recherchable = recherchable
    }

    /// Les lettres tapées à moins d'une seconde l'une de l'autre se suivent, comme dans les menus
    /// du système ; au-delà, la frappe recommence.
    public static var delaiDeFrappe: TimeInterval { 1 }

    /// La recherche, en tête de liste : au-delà des rangées visibles, sauter de lettre en lettre ne suffit plus.
    public var avecRecherche: Bool { recherchable && propositions.count > ListeDeSuggestions<Valeur>.rangeesVisibles }

    public var libelleEngage: String { propositions.first { $0.valeur == engagee }?.libelle ?? "" }

    public func trouvees(_ etat: EtatDuSelecteur) -> [Suggestions.Trouvee<Valeur>] {
        Suggestions.filtrer(propositions, par: avecRecherche ? etat.recherche : "")
    }

    /// La liste, la valeur engagée cochée et montrée. Au clavier, la valeur engagée surlignée,
    /// sinon la première rangée ; à la souris, rien de surligné.
    public func ouvrir(_ etat: inout EtatDuSelecteur, auClavier: Bool) {
        etat = EtatDuSelecteur(ouverte: true)
        let trouvees = trouvees(etat)
        etat.surlignee = auClavier ? trouvees.firstIndex { $0.proposition.valeur == engagee } ?? (trouvees.isEmpty ? nil : 0) : nil
    }

    public func fermer(_ etat: inout EtatDuSelecteur) {
        etat = EtatDuSelecteur()
    }

    /// Un clic sur le sélecteur : la liste s'ouvre, ou se ferme.
    public func basculer(_ etat: inout EtatDuSelecteur) {
        if etat.ouverte { fermer(&etat) } else { ouvrir(&etat, auClavier: false) }
    }

    /// ↓ (`pas` 1) ou ↑ (-1) : ouvre la liste fermée, sinon déplace le surlignage.
    public func parcourir(_ pas: Int, _ etat: inout EtatDuSelecteur) {
        guard etat.ouverte else { return ouvrir(&etat, auClavier: true) }
        etat.surlignee = Suggestions.voisine(de: etat.surlignee, pas: pas, parmi: trouvees(etat).count)
    }

    /// Une frappe à l'instant `instant` (en secondes) : la liste s'ouvre au besoin ; la recherche
    /// filtre, la première trouvée surlignée ; sinon la première option qui commence par la frappe
    /// se surligne (rien ne bouge si aucune).
    public func taper(_ texte: String, a instant: TimeInterval, _ etat: inout EtatDuSelecteur) {
        if !etat.ouverte { ouvrir(&etat, auClavier: true) }
        if avecRecherche {
            etat.recherche += texte
            etat.surlignee = trouvees(etat).isEmpty ? nil : 0
            return
        }
        if instant - etat.derniereFrappe > Self.delaiDeFrappe { etat.frappe = "" }
        etat.frappe += texte
        etat.derniereFrappe = instant
        if let index = Suggestions.premiere(commencantPar: etat.frappe, dans: trouvees(etat)) { etat.surlignee = index }
    }

    /// ⌫ : la recherche perd sa dernière lettre ; la frappe recommence.
    public func effacer(_ etat: inout EtatDuSelecteur) {
        guard avecRecherche else { return etat.frappe = "" }
        guard !etat.recherche.isEmpty else { return }
        etat.recherche.removeLast()
        etat.surlignee = trouvees(etat).isEmpty ? nil : 0
    }

    /// Espace : ouvre la liste fermée ; au milieu d'une frappe (« Apple Intelligence »), une lettre
    /// comme une autre ; sinon choisit, comme ⏎.
    public func espace(a instant: TimeInterval, _ etat: inout EtatDuSelecteur) -> Valeur? {
        guard etat.ouverte else {
            ouvrir(&etat, auClavier: true)
            return nil
        }
        let enFrappe = avecRecherche ? !etat.recherche.isEmpty : !etat.frappe.isEmpty && instant - etat.derniereFrappe <= Self.delaiDeFrappe
        guard !enFrappe else {
            taper(" ", a: instant, &etat)
            return nil
        }
        return entrer(&etat)
    }

    /// ⏎, la liste ouverte : choisit la rangée surlignée, sinon la ferme. nil : rien à engager.
    public func entrer(_ etat: inout EtatDuSelecteur) -> Valeur? {
        guard etat.ouverte else { return nil }
        let trouvees = trouvees(etat)
        guard let index = etat.surlignee, trouvees.indices.contains(index) else {
            fermer(&etat)
            return nil
        }
        return choisir(trouvees[index].proposition, &etat)
    }

    /// Une rangée choisie (clic, ⏎) : sa valeur, à engager ; nil si c'est déjà elle.
    public func choisir(_ proposition: Proposition<Valeur>, _ etat: inout EtatDuSelecteur) -> Valeur? {
        fermer(&etat)
        return proposition.valeur == engagee ? nil : proposition.valeur
    }

    /// ⎋ : ferme la liste. Faux : fermée, la touche passe (une feuille s'annule).
    public func echapper(_ etat: inout EtatDuSelecteur) -> Bool {
        guard etat.ouverte else { return false }
        fermer(&etat)
        return true
    }

    /// Une touche, par le caractère qu'elle tape (`characters` : jamais par la position de la
    /// touche, et une touche morte — l'accent circonflexe d'un clavier AZERTY — compose sa lettre,
    /// « ê », avant d'arriver) : ↓↑, espace, une lettre ; la liste ouverte, ⏎ (du clavier ou du
    /// pavé), ⎋, ⌫ et ⇥. Les touches de fonction, une touche morte seule (rien de tapé) et celles
    /// qui portent ⌘ ⌃ ⌥ passent.
    public static func geste(_ caracteres: String?, commande: Bool, ouverte: Bool) -> GesteDuSelecteur? {
        guard !commande, let caracteres, caracteres.count == 1, let scalaire = caracteres.unicodeScalars.first else { return nil }
        switch caracteres {
        case "\u{F701}": return .parcourir(1)
        case "\u{F700}": return .parcourir(-1)
        case "\r", "\u{3}": return ouverte ? .entrer : nil
        case " ": return .espace
        case "\u{1b}": return ouverte ? .echapper : nil
        case "\u{7f}": return ouverte ? .effacer : nil
        case "\t", "\u{19}": return ouverte ? .tabuler : nil
        default:
            // Les touches de fonction d'AppKit vivent dans la zone privée F700–F8FF.
            let fonction = (0xF700 ... 0xF8FF).contains(scalaire.value)
            return fonction || scalaire.properties.generalCategory == .control ? nil : .taper(caracteres)
        }
    }
}

/// Le sélecteur de la trousse : une option parmi une liste fermée, au dessin d'un champ compact
/// (`.f.cmp`, la valeur et le chevron), qui ouvre sous lui la liste du champ à suggestions (même
/// liste, même largeur, la valeur cochée). Pas de texte à saisir : rien d'invalide. Clic, espace ou
/// ↓ ouvrent ; la frappe filtre (plus de huit options, `rechercher` en invite) ou saute à une
/// option ; ⏎ choisit, ⎋ ferme, un clic dehors ou ⇥ ferment sans rien changer. La conduite est
/// celle de `ConduiteDuSelecteur`. Une option peut porter un symbole (`Proposition.symbole`), montré
/// devant son libellé ; `symbolesSeuls` : le symbole seul, le libellé ne reste qu'à VoiceOver et à
/// l'infobulle (un choix d'icône), sans recherche. Il prend la largeur qu'on lui donne
/// (`largeur-nav` × 0,9 au moins ; dans une `RangeeReglage`, celle de sa valeur) ; une valeur plus
/// longue se coupe, entière en infobulle.
public struct SelecteurEnListe<Valeur: Hashable>: View {
    public let titre: String
    @Binding public var selection: Valeur
    public let propositions: [Proposition<Valeur>]
    public var chargement = false
    /// Ce que dit la liste vide.
    public let vide: String
    /// L'invite de la recherche, en tête d'une liste de plus de huit options.
    public var rechercher: String?
    public var symbolesSeuls = false

    @State private var etat = EtatDuSelecteur()
    @FocusState private var focalise: Bool
    @Environment(\.isEnabled) private var actif
    @Environment(\.hoteDesSuggestions) private var hote
    @Environment(\.couleursSynseria) private var c

    public init(_ titre: String, selection: Binding<Valeur>, propositions: [Proposition<Valeur>], chargement: Bool = false,
         vide: String, rechercher: String? = nil, symbolesSeuls: Bool = false) {
        (self.titre, _selection, self.propositions, self.chargement) = (titre, selection, propositions, chargement)
        (self.vide, self.rechercher, self.symbolesSeuls) = (vide, rechercher, symbolesSeuls)
    }

    /// Une liste d'options écrite d'avance, jamais vide : (valeur, libellé).
    public init(_ titre: String, selection: Binding<Valeur>, options: [(valeur: Valeur, libelle: String)], rechercher: String? = nil) {
        self.init(titre, selection: selection, propositions: options.map { Proposition(valeur: $0.valeur, libelle: $0.libelle) },
                  vide: "", rechercher: rechercher)
    }

    private var conduite: ConduiteDuSelecteur<Valeur> {
        ConduiteDuSelecteur(propositions: propositions, engagee: selection, recherchable: !symbolesSeuls)
    }

    private var estOuverte: Bool { actif && etat.ouverte }
    private var choisie: Proposition<Valeur>? { propositions.first { $0.valeur == selection } }

    /// `.f.slc` : `largeur-nav` × 0,9 au moins, filet et air compris — `cadreDeChamp` les ajoute ; le
    /// symbole seul n'en demande pas tant.
    private var largeurMinimale: CGFloat {
        symbolesSeuls ? 0 : Jetons.largeurNav * 0.9 - 2 * (Jetons.espace3 + Jetons.epaisseurFilet)
    }

    public var body: some View {
        let liste = estOuverte ? AnyView(listeOuverte) : nil
        let hauteur = ListeDeSuggestions<Valeur>.hauteur(pour: conduite.trouvees(etat), recherche: conduite.avecRecherche)
        bouton
            .anchorPreference(key: CleDeLaListeOuverte.self, value: .bounds) { ancre in
                hote ? liste.map { ListeOuverte(ancre: ancre, hauteur: hauteur, contenu: $0, fermer: { fermer() }) } : nil
            }
            .overlay(alignment: .topLeading) {
                if !hote, let liste { PoseDeLaListe(champ: nil, hauteur: hauteur) { liste } }
            }
            .zIndex(estOuverte ? 1 : 0)
            .onChange(of: actif) { _, oui in if !oui { conduite.fermer(&etat) } }
            // Le focus parti ailleurs (⇥, un autre contrôle) n'y laisse pas une liste ouverte.
            .onChange(of: focalise) { _, oui in if !oui { conduite.fermer(&etat) } }
            .onDisappear { conduite.fermer(&etat) }
    }

    private var bouton: some View {
        HStack(spacing: Jetons.espace2) {
            if let symbole = choisie?.symbole {
                Image(systemName: symbole)
                    .font(.system(size: Jetons.tailleIcone))
                    .foregroundStyle(c.encre.couleur)
                    .frame(width: Jetons.tailleIcone, height: Jetons.tailleIcone)
            }
            if !symbolesSeuls || choisie?.symbole == nil {
                Text(conduite.libelleEngage)
                    .font(Jetons.typoCorps.font)
                    .foregroundStyle(c.encre.couleur)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.down")
                .font(.system(size: Jetons.diametreMini))
                .foregroundStyle(c.encre2.couleur)
                .frame(width: Jetons.tailleIcone, height: Jetons.tailleIcone)
        }
        .frame(minWidth: largeurMinimale)
        .cadreDeChamp(focalise: focalise || estOuverte, compact: true)
        .contentShape(.rect)
        .focusable(interactions: .activate)
        .focused($focalise)
        .curseurDeClic(actif)
        .help(conduite.libelleEngage)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(titre)
        .accessibilityValue(conduite.libelleEngage)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { basculer() }
        .ouvreSonMenu(basculer)
        #if os(macOS)
        // La liste ouverte prend le clavier même sans focus (un clic ne le donne qu'avec la
        // navigation au clavier du système).
        .background(PriseDeLaListe(touches: actif && (focalise || estOuverte), ouverte: estOuverte,
                                   clic: basculer, ailleurs: { focalise = false }, replier: fermer,
                                   touche: touche))
        #else
        .onTapGesture(perform: basculer)
        #endif
    }

    private var listeOuverte: some View {
        ListeDeSuggestions(trouvees: conduite.trouvees(etat), propositions: propositions, choisie: selection,
                           surlignee: etat.surlignee, chargement: chargement, vide: vide,
                           recherche: conduite.avecRecherche ? etat.recherche : nil, rechercher: rechercher,
                           symbolesSeuls: symbolesSeuls, surligner: { etat.surlignee = $0 }, choisir: choisirALaSouris)
    }

    private func basculer() {
        guard actif else { return }
        conduite.basculer(&etat)
    }

    /// Fermée par la souris (un clic dehors) ou par un autre contrôle qui ouvre la sienne : la liste
    /// part sans rien changer et le focus avec elle, rien ne reste allumé. ⏎ et ⎋ gardent le focus :
    /// c'est le repère du clavier.
    private func fermer() {
        conduite.fermer(&etat)
        focalise = false
    }

    /// Choisie à la souris, la liste fermée ne garde pas le focus : rien ne reste allumé.
    private func choisirALaSouris(_ proposition: Proposition<Valeur>) {
        engager(conduite.choisir(proposition, &etat))
        focalise = false
    }

    private func engager(_ retenue: Valeur?) {
        if let retenue, retenue != selection { selection = retenue }
    }

    #if os(macOS)
    /// Vrai : la touche est au sélecteur, elle ne va pas plus loin. La rangée qu'elle surligne se
    /// dit (au clavier seulement : le survol de la souris ne parle pas).
    private func touche(_ evenement: NSEvent) -> Bool {
        let commande = !evenement.modifierFlags.intersection([.command, .control, .option]).isEmpty
        guard let geste = ConduiteDuSelecteur<Valeur>.geste(evenement.characters, commande: commande,
                                                             ouverte: etat.ouverte) else { return false }
        let instant = evenement.timestamp, avant = etat.surlignee
        defer { annoncer(si: avant) }
        switch geste {
        case .parcourir(let pas): conduite.parcourir(pas, &etat)
        case .entrer: engager(conduite.entrer(&etat))
        case .espace: engager(conduite.espace(a: instant, &etat))
        case .echapper: return conduite.echapper(&etat)
        case .effacer: conduite.effacer(&etat)
        case .tabuler:
            conduite.fermer(&etat)
            return false
        case .taper(let texte): conduite.taper(texte, a: instant, &etat)
        }
        return true
    }

    private func annoncer(si avant: Int?) {
        let trouvees = conduite.trouvees(etat)
        guard etat.ouverte, let index = etat.surlignee, index != avant, trouvees.indices.contains(index) else { return }
        AccessibilityNotification.Announcement(trouvees[index].proposition.libelle).post()
    }
    #endif
}

#if os(macOS)
/// Ce que le champ à suggestions ou le sélecteur prend avant sa fenêtre : les touches d'une saisie
/// en cours (`touches`) — sans cela, le bouton par défaut d'une feuille (« Enregistrer ») et celui
/// d'annulation les prennent : l'app passe ses équivalents avant le répondeur, `onKeyPress` ne vient
/// qu'après eux, et l'hôte SwiftUI traite les siens avant ses sous-vues. Un moniteur local, posé
/// tant que la saisie est en cours et pour la seule fenêtre du contrôle, donne la touche à `touche`
/// (vrai : prise). Et le clic sur le contrôle, que le texte focalisé garderait pour lui : un second
/// moniteur le voit passer sans le prendre (et, hors du contrôle, la liste fermée, appelle
/// `ailleurs`) — sauf quand la liste d'un autre contrôle de la fenêtre est ouverte : ce clic-là la
/// ferme (ou choisit une de ses rangées, posée sur ce contrôle). La fenêtre qui n'est plus la clé
/// (une autre app, une feuille, la fenêtre fermée) replie la liste. Rien n'est observé hors de l'app.
public struct PriseDeLaListe: NSViewRepresentable {
    public let touches: Bool
    public let ouverte: Bool
    public let clic: () -> Void
    public let ailleurs: () -> Void
    public let replier: () -> Void
    public let touche: (NSEvent) -> Bool

    public init(touches: Bool, ouverte: Bool, clic: @escaping () -> Void, ailleurs: @escaping () -> Void, replier: @escaping () -> Void, touche: @escaping (NSEvent) -> Bool) {
        self.touches = touches
        self.ouverte = ouverte
        self.clic = clic
        self.ailleurs = ailleurs
        self.replier = replier
        self.touche = touche
    }

    /// Le champ texte : ⏎ et ⎋ (sans modificateur, par le caractère, jamais par la position de la
    /// touche) lui sont rendus, qui les traite comme une frappe.
    public static func rendreAuChamp(_ evenement: NSEvent) -> Bool {
        let modificateurs = evenement.modifierFlags.intersection(.deviceIndependentFlagsMask).subtracting([.numericPad, .function, .capsLock])
        guard modificateurs.isEmpty, let fenetre = evenement.window,
              ["\u{1b}", "\r", "\u{3}"].contains(evenement.charactersIgnoringModifiers) else { return false }
        fenetre.sendEvent(evenement)
        return true
    }

    /// Une liste de contrôle ouverte dans `fenetre` : un clic hors du contrôle est pour elle (la
    /// fermer, choisir une rangée), pas pour rendre le focus.
    @MainActor public static func uneListeOuverte(dans fenetre: NSWindow) -> Bool {
        Vue.ouverte?.window === fenetre
    }

    public func makeNSView(context _: Context) -> Vue { Vue() }

    public func updateNSView(_ vue: Vue, context _: Context) {
        vue.regler(touches: touches, ouverte: ouverte, clic: clic, ailleurs: ailleurs, replier: replier, touche: touche)
    }

    public static func dismantleNSView(_ vue: Vue, coordinator _: ()) { vue.retirer() }

    public final class Vue: NSView {
        /// Le contrôle dont la liste est ouverte, le seul de l'app.
        public static var ouverte: Vue? { Titulaire.deLaListe.titulaire as? Vue }

        private var prendLesTouches = false
        /// Un autre contrôle a ouvert sa liste : celle-ci ne reprend pas la main avant d'avoir été
        /// fermée, même si sa liaison n'a pas encore suivi.
        private var cedee = false
        private var clic: () -> Void = {}
        private var ailleurs: () -> Void = {}
        private var replier: () -> Void = {}
        private var touche: (NSEvent) -> Bool = { _ in false }
        private var touches: Any?
        private var souris: Any?
        private weak var fenetreSuivie: NSWindow?

        public override func hitTest(_: NSPoint) -> NSView? { nil }

        public func regler(touches: Bool, ouverte: Bool, clic: @escaping () -> Void, ailleurs: @escaping () -> Void,
                    replier: @escaping () -> Void, touche: @escaping (NSEvent) -> Bool) {
            (prendLesTouches, self.clic, self.ailleurs, self.replier, self.touche) = (touches, clic, ailleurs, replier, touche)
            if ouverte {
                if !cedee, Self.ouverte !== self { Titulaire.deLaListe.prendre(self) { [weak self] in self?.ceder() } }
            } else {
                cedee = false
                Titulaire.deLaListe.lacher(self)
            }
            poser()
        }

        /// Un autre contrôle ouvre sa liste : celle-ci se replie, après la mise à jour en cours
        /// (l'écrire pendant celle de l'autre contrôle est interdit).
        private func ceder() {
            cedee = true
            let replier = replier
            Task { @MainActor in replier() }
        }

        public override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            window == nil ? retirer() : poser()
        }

        private func poser() {
            guard let fenetre = window else { return retirer() }
            if fenetreSuivie !== fenetre {
                NotificationCenter.default.removeObserver(self, name: NSWindow.didResignKeyNotification, object: nil)
                NotificationCenter.default.addObserver(self, selector: #selector(fenetreQuittee),
                                                       name: NSWindow.didResignKeyNotification, object: fenetre)
                fenetreSuivie = fenetre
            }
            if souris == nil {
                souris = NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { [weak self] evenement in
                    MainActor.assumeIsolated { self?.voirLeClic(evenement) }
                    return evenement
                }
            }
            if prendLesTouches, touches == nil {
                touches = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] evenement in
                    MainActor.assumeIsolated { self?.prendre(evenement) ?? false } ? nil : evenement
                }
            } else if !prendLesTouches, let touches {
                NSEvent.removeMonitor(touches)
                self.touches = nil
            }
        }

        public func retirer() {
            for moniteur in [touches, souris].compactMap(\.self) { NSEvent.removeMonitor(moniteur) }
            (touches, souris) = (nil, nil)
            NotificationCenter.default.removeObserver(self, name: NSWindow.didResignKeyNotification, object: nil)
            fenetreSuivie = nil
            Titulaire.deLaListe.lacher(self)
        }

        @objc private func fenetreQuittee(_: Notification) {
            if Self.ouverte === self { replier() }
        }

        /// Un clic sur le contrôle l'ouvre. Un clic ailleurs, une saisie en cours et la liste fermée
        /// (la liste ouverte, l'hôte s'en charge) : `ailleurs` passe avant le bouton cliqué — un
        /// bouton ne prend pas le focus, « Enregistrer » aurait l'ancienne valeur.
        private func voirLeClic(_ evenement: NSEvent) {
            guard let fenetre = window, evenement.window === fenetre, estVue else { return }
            guard recoitLeClic(evenement) else {
                if prendLesTouches, Self.ouverte !== self { ailleurs() }
                return
            }
            guard Self.ouverte === self || !PriseDeLaListe.uneListeOuverte(dans: fenetre) else { return }
            clic()
        }

        private func prendre(_ evenement: NSEvent) -> Bool {
            guard let fenetre = window, evenement.window === fenetre else { return false }
            return touche(evenement)
        }
    }
}

extension NSView {
    /// Vue de l'utilisateur : ni cachée, ni sous un ancêtre effacé (une page gardée montée à
    /// l'opacité nulle) — un clic à sa place est pour ce qui se voit.
    fileprivate var estVue: Bool {
        !isHiddenOrHasHiddenAncestor && !sequence(first: self, next: \.superview).contains { $0.alphaValue == 0 }
    }

    /// Le clic tombe sur la part visible de la vue : celle qu'une vue qui défile a rognée (sous une
    /// barre, hors du cadre) ne le reçoit pas. Bornée à la vue : une vue qui ne rogne pas
    /// (`clipsToBounds` faux, celles de SwiftUI) a un `visibleRect` qui déborde jusqu'au premier
    /// ancêtre qui rogne : sinon chaque contrôle d'une carte recevrait le clic de tous.
    public func recoitLeClic(_ evenement: NSEvent) -> Bool {
        visibleRect.intersection(bounds).contains(convert(evenement.locationInWindow, from: nil))
    }
}

/// Le focus rendu au clic ailleurs : un champ qui édite (son éditeur de champ, le premier répondeur)
/// cesse d'éditer quand on clique hors de lui — le fond de la fenêtre, la plaque, un bouton —, comme
/// le veut l'utilisateur, alors qu'AppKit le garderait. Le clic n'est pas pris : il va ensuite à ce
/// qu'il touche (un autre champ prend le focus lui-même). Une liste ouverte dans la fenêtre garde le
/// clic pour elle (la fermer, choisir une rangée) ; c'est elle qui rend le focus. Rien n'est observé
/// hors de l'app ; le moniteur n'est posé que pour le champ focalisé.
private struct PriseDuClicAilleurs: NSViewRepresentable {
    let actif: Bool
    /// nil : rendre le focus de l'éditeur de champ ; sinon ce que fait le contrôle (un enregistreur se désarme).
    let quitter: (() -> Void)?

    func makeNSView(context _: Context) -> Vue { Vue() }

    func updateNSView(_ vue: Vue, context _: Context) { vue.regler(actif: actif, quitter: quitter) }

    static func dismantleNSView(_ vue: Vue, coordinator _: ()) { vue.regler(actif: false, quitter: nil) }

    final class Vue: NSView {
        private var moniteur: Any?
        private var quitter: (() -> Void)?

        public override func hitTest(_: NSPoint) -> NSView? { nil }

        public func regler(actif: Bool, quitter: (() -> Void)?) {
            self.quitter = quitter
            if actif, moniteur == nil {
                moniteur = NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { [weak self] evenement in
                    MainActor.assumeIsolated { self?.voirLeClic(evenement) }
                    return evenement
                }
            } else if !actif, let moniteur {
                NSEvent.removeMonitor(moniteur)
                self.moniteur = nil
            }
        }

        private func voirLeClic(_ evenement: NSEvent) {
            guard let fenetre = window, evenement.window === fenetre, estVue, !recoitLeClic(evenement),
                  !PriseDeLaListe.uneListeOuverte(dans: fenetre) else { return }
            if let quitter { return quitter() }
            let cadre = convert(bounds, to: nil)
            Self.rendreLeFocus(dans: fenetre, cadre: cadre)
            // Une fois le clic passé, encore : SwiftUI, qui prend le clic sur son fond, rend le
            // clavier au premier champ de la fenêtre — souvent le nôtre. Le cadre est gardé, pas la
            // vue : le focus rendu la démonte (`quitteAuClicAilleurs` ne la pose que focalisée).
            Task { @MainActor [weak fenetre] in
                guard let fenetre else { return }
                Self.rendreLeFocus(dans: fenetre, cadre: cadre)
            }
        }

        /// Le champ focalisé est le nôtre (son éditeur est dans `cadre`, en coordonnées de la
        /// fenêtre) : il cesse d'éditer. Un autre champ cliqué garde le focus qu'il vient de prendre.
        private static func rendreLeFocus(dans fenetre: NSWindow, cadre: CGRect) {
            guard let editeur = fenetre.firstResponder as? NSTextView, editeur.isFieldEditor, editeur.window === fenetre,
                  cadre.intersects(editeur.convert(editeur.bounds, to: nil)) else { return }
            fenetre.makeFirstResponder(nil)
        }
    }
}
#endif

extension View {
    /// Un clic hors du contrôle, `actif` (focalisé, armé), le lui fait quitter : `quitter`, sinon
    /// l'éditeur du champ rend le focus (`PriseDuClicAilleurs`). Le cadre des champs (`cadreDeChamp`)
    /// le pose ; un champ qui dessine le sien aussi.
    @ViewBuilder public func quitteAuClicAilleurs(_ actif: Bool, quitter: (() -> Void)? = nil) -> some View {
        #if os(macOS)
        // Posée seulement quand elle sert : une vue AppKit ne se dessine pas dans un `ImageRenderer`.
        background { if actif { PriseDuClicAilleurs(actif: true, quitter: quitter) } }
        #else
        self
        #endif
    }
}

/// Pose la liste dans ce qui la contient (la racine de l'hôte, sinon le champ même) : mesurée à la
/// largeur de son contenu, puis placée par `cadreDeLaListe` — la seule règle de sa place.
private struct PoseDeLaListe: Layout {
    /// Le champ dans la racine ; nil : la liste se pose dans le champ, rien ne la borne que `largeur-feuille`.
    let champ: CGRect?
    let hauteur: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews _: Subviews, cache _: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        guard let liste = subviews.first else { return }
        let contenu = liste.sizeThatFits(ProposedViewSize(width: nil, height: hauteur)).width
        let cadre = Suggestions.cadreDeLaListe(sous: champ ?? CGRect(origin: .zero, size: bounds.size), contenu: contenu,
                                               hauteur: hauteur,
                                               dans: champ == nil ? CGSize(width: CGFloat.infinity, height: .infinity) : bounds.size)
        liste.place(at: CGPoint(x: bounds.minX + cadre.minX, y: bounds.minY + cadre.minY), proposal: ProposedViewSize(cadre.size))
    }
}

/// La liste d'un champ à suggestions ou d'un sélecteur (`.cbx .mnu`) : une carte sur la plaque,
/// son filet, `rayon-2` ; des rangées de menu (`.mi`) — la choisie cochée, la surlignée pleine
/// `accent`, la saisie sur le fond du choix (`mark`) ; huit rangées, puis elle défile. Vide, elle le
/// dit ; en attente du serveur, l'activité. `recherche` : ce qui filtre, en tête (`.cbx .rch`) ;
/// `etiquettes` : une puce par étiquette, en tête (`.cbx .eti`), la prise filtre. Les étiquettes
/// d'une proposition sont des badges au bout de sa rangée.
public struct ListeDeSuggestions<Valeur: Hashable>: View {
    public let trouvees: [Suggestions.Trouvee<Valeur>]
    /// Toutes les propositions : la liste prend la largeur de la plus longue, filtrée ou non — elle
    /// ne saute pas à la frappe.
    public var propositions: [Proposition<Valeur>] = []
    public let choisie: Valeur?
    public let surlignee: Int?
    public var chargement = false
    public let vide: String
    /// La recherche tapée, en tête de liste ; nil : pas de recherche.
    public var recherche: String?
    /// Son invite, tant que rien n'est tapé.
    public var rechercher: String?
    /// Le symbole seul de chaque rangée, son libellé à VoiceOver et à l'infobulle.
    public var symbolesSeuls = false
    /// Les puces en tête de liste ; vide : pas de puces.
    public var etiquettes: [String] = []
    /// L'étiquette qui filtre, sa puce prise.
    public var etiquette: String?
    public var surligner: (Int) -> Void = { _ in }
    /// Une puce touchée : son étiquette.
    public var filtrer: (String) -> Void = { _ in }
    public var choisir: (Proposition<Valeur>) -> Void = { _ in }

    public init(trouvees: [Suggestions.Trouvee<Valeur>], propositions: [Proposition<Valeur>] = [], choisie: Valeur?, surlignee: Int?,
                chargement: Bool = false, vide: String, recherche: String? = nil, rechercher: String? = nil, symbolesSeuls: Bool = false,
                etiquettes: [String] = [], etiquette: String? = nil, surligner: @escaping (Int) -> Void = { _ in },
                filtrer: @escaping (String) -> Void = { _ in }, choisir: @escaping (Proposition<Valeur>) -> Void = { _ in }) {
        self.trouvees = trouvees
        self.propositions = propositions
        self.choisie = choisie
        self.surlignee = surlignee
        self.chargement = chargement
        self.vide = vide
        self.recherche = recherche
        self.rechercher = rechercher
        self.symbolesSeuls = symbolesSeuls
        self.etiquettes = etiquettes
        self.etiquette = etiquette
        self.surligner = surligner
        self.filtrer = filtrer
        self.choisir = choisir
    }
    @Environment(\.couleursSynseria) private var c

    /// `.cbx .mnu` : huit rangées visibles, puis elle défile.
    public nonisolated static var rangeesVisibles: Int { 8 }

    /// Les rangées de la liste, un titre de groupe compté pour une.
    public static func rangees(_ trouvees: [Suggestions.Trouvee<Valeur>]) -> Int {
        trouvees.count + trouvees.indices.filter { Suggestions.titre(avant: $0, dans: trouvees) != nil }.count
    }

    /// Sa hauteur, connue avant d'être posée : l'hôte place la liste sans la mesurer d'abord.
    /// La recherche et les puces ajoutent chacune leur rangée et l'air qui la sépare.
    public static func hauteur(pour trouvees: [Suggestions.Trouvee<Valeur>], recherche: Bool = false, etiquettes: Bool = false) -> CGFloat {
        let tete = (recherche ? 1 : 0) + (etiquettes ? 1 : 0)
        return CGFloat(min(max(rangees(trouvees), 1), rangeesVisibles)) * Jetons.hauteurControle + 2 * Jetons.espace1
            + CGFloat(tete) * (Jetons.hauteurControle + Jetons.espace1)
    }

    public var body: some View {
        let forme = RoundedRectangle(cornerRadius: Jetons.rayon2, style: .circular)
        return VStack(spacing: 0) {
            if let recherche {
                RangeeDeRecherche(texte: recherche, invite: rechercher)
                    .padding([.horizontal, .top], Jetons.espace1)
            }
            if !etiquettes.isEmpty {
                RangeeDEtiquettes(etiquettes: etiquettes, prise: etiquette, filtrer: filtrer)
                    .padding([.horizontal, .top], Jetons.espace1)
            }
            rangees
        }
        // Les marges de défilement d'autour (un volet serré, et la feuille qu'il ouvre) traversent
        // jusqu'ici par l'environnement : une rangée seule descendait sous une bande vide. Chaque
        // placement se remet à zéro : celui par défaut ne couvre pas une marge posée pour l'un d'eux.
        .contentMargins(0, for: .scrollContent)
        .contentMargins(0, for: .scrollIndicators)
        // Pleine, même quand l'app voile sa plaque (le verre) : on ne lit pas à travers une liste.
        .background(c.plaque.voile(1).couleur, in: forme)
        .overlay { forme.strokeBorder(c.filet.couleur, lineWidth: Jetons.epaisseurFilet) }
        .clipShape(forme)
        // Un clic dans la liste hors d'une rangée (la recherche, l'air entre les rangées) lui
        // reste : sans cela, il tombe sur le fond de l'hôte, qui la ferme.
        .contentShape(forme)
        .onTapGesture {}
    }

    private var rangees: some View {
        let rangees = Self.rangees(trouvees)
        return ScrollViewReader { lecteur in
            ScrollView {
                VStack(spacing: 0) {
                    // La largeur de la liste : chaque libellé et chaque titre, dans sa rangée, sans hauteur.
                    ZStack {
                        ForEach(Array(propositions.enumerated()), id: \.offset) { _, proposition in
                            RangeeDeSuggestion(trouvee: Suggestions.Trouvee(proposition: proposition, plage: nil), choisie: false,
                                               surlignee: false, symboleSeul: symbolesSeuls, surligner: {}, choisir: {})
                        }
                        ForEach(Array(Set(propositions.compactMap(\.groupe))), id: \.self) { TitreDeGroupe(titre: $0) }
                        if !etiquettes.isEmpty { RangeeDEtiquettes(etiquettes: etiquettes, prise: etiquette, defile: false, filtrer: { _ in }) }
                    }
                    .frame(height: 0)
                    .hidden()
                    .accessibilityHidden(true)
                    if trouvees.isEmpty {
                        HStack(spacing: Jetons.espace2) {
                            if chargement { RoueDActivite() } else { Text(vide).foregroundStyle(c.encre2.couleur) }
                        }
                        .font(Jetons.typoCorps.font)
                        .padding(.horizontal, Jetons.espace2)
                        .frame(maxWidth: .infinity, minHeight: Jetons.hauteurControle, alignment: .leading)
                    }
                    ForEach(Array(trouvees.enumerated()), id: \.offset) { index, trouvee in
                        if let titre = Suggestions.titre(avant: index, dans: trouvees) { TitreDeGroupe(titre: titre) }
                        RangeeDeSuggestion(trouvee: trouvee, choisie: trouvee.proposition.valeur == choisie,
                                           surlignee: index == surlignee, symboleSeul: symbolesSeuls, surligner: { surligner(index) },
                                           choisir: { choisir(trouvee.proposition) })
                            .id(index)
                    }
                }
            }
            .scrollIndicators(rangees > Self.rangeesVisibles ? .automatic : .never)
            .frame(height: Self.hauteur(pour: trouvees) - 2 * Jetons.espace1)
            // L'air autour du défilement, pas dans son contenu : une vue AppKit défilante se dessine
            // au-dessus du filet et ne suit pas l'arrondi, une rangée défilée y passait par-dessus.
            .padding(Jetons.espace1)
            // Ouverte, la valeur engagée se montre, même au-delà de la huitième rangée.
            .onAppear {
                if let index = surlignee ?? trouvees.firstIndex(where: { $0.proposition.valeur == choisie }) {
                    lecteur.scrollTo(index, anchor: .center)
                }
            }
            .onChange(of: surlignee) { _, index in if let index { lecteur.scrollTo(index) } }
        }
    }
}

/// La recherche d'un sélecteur, en tête de sa liste (`.cbx .rch`) : la loupe, ce qui est tapé et le
/// point d'insertion (`.caret`), sur le fond teinté, `rayon-1`. La frappe va au sélecteur, qui la
/// lui passe : rien à focaliser, la saisie est prise dès l'ouverture — le point d'insertion le dit.
private struct RangeeDeRecherche: View {
    let texte: String
    let invite: String?
    @Environment(\.couleursSynseria) private var c

    var body: some View {
        HStack(spacing: Jetons.espace2) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: Jetons.diametreMini))
                .foregroundStyle(c.encre2.couleur)
                .frame(width: Jetons.tailleIcone)
            HStack(spacing: 0) {
                if !texte.isEmpty { Text(texte).foregroundStyle(c.encre.couleur) }
                PointDInsertion()
                if texte.isEmpty { Text(invite ?? "").foregroundStyle(c.encre3.couleur) }
            }
            .lineLimit(1)
            Spacer(minLength: 0)
        }
        .font(Jetons.typoCorps.font)
        .padding(.horizontal, Jetons.espace2)
        .frame(height: Jetons.hauteurControle)
        .background(c.fondTeinte.couleur, in: .rect(cornerRadius: Jetons.rayon1, style: .circular))
        #if os(macOS)
        .pointerStyle(.horizontalText)
        #endif
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(invite ?? "")
        .accessibilityValue(texte)
    }
}

/// Les puces des étiquettes, en tête de la liste (`.cbx .eti`) : la prise sur le fond du choix, avec
/// sa coche ; une seule à la fois, la toucher encore rend toute la liste. La liste prend leur
/// largeur ; plus larges que l'hôte même, elles défilent de côté. Un clic ne prend ni le focus ni la saisie : la frappe reste au champ.
private struct RangeeDEtiquettes: View {
    let etiquettes: [String]
    let prise: String?
    /// Faux : la rangée entière, pour mesurer la largeur de la liste.
    var defile = true
    let filtrer: (String) -> Void

    var body: some View {
        Group {
            if defile {
                ScrollView(.horizontal) { puces }.scrollIndicators(.never)
            } else {
                puces
            }
        }
        .frame(height: Jetons.hauteurControle)
    }

    private var puces: some View {
        HStack(spacing: Jetons.espace1) {
            ForEach(etiquettes, id: \.self) { etiquette in
                Puce(libelle: etiquette, choisie: etiquette == prise)
                    .onTapGesture { filtrer(etiquette) }
                    .accessibilityAddTraits(etiquette == prise ? [.isButton, .isSelected] : .isButton)
                    .accessibilityAction { filtrer(etiquette) }
            }
        }
        .padding(.horizontal, Jetons.espace1)
        .frame(height: Jetons.hauteurControle)
    }
}

/// Le point d'insertion (`.caret`) : un trait d'`accent`, allumé une moitié de `duree-boucle`,
/// éteint l'autre, calculé depuis la date (aucune animation en boucle) ; fixe si le système
/// réduit les animations.
private struct PointDInsertion: View {
    @Environment(\.couleursSynseria) private var c
    @Environment(\.accessibilityReduceMotion) private var reduire

    var body: some View {
        TimelineView(.periodic(from: .now, by: Jetons.dureeBoucle / 2)) { contexte in
            let phase = contexte.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: Jetons.dureeBoucle)
            Rectangle()
                .fill(c.accent.couleur)
                .frame(width: 2, height: Jetons.tailleIcone)
                .opacity(reduire || phase < Jetons.dureeBoucle / 2 ? 1 : 0)
        }
        .padding(.horizontal, 1)
        .accessibilityHidden(true)
    }
}

/// Le titre d'un groupe de la liste (`.cbx .mg`) : en micro, à l'encre secondaire, aligné sur les
/// libellés ; ni survolé, ni choisi, ni parcouru par ↑↓.
private struct TitreDeGroupe: View {
    let titre: String
    @Environment(\.couleursSynseria) private var c

    var body: some View {
        Text(titre)
            .font(Jetons.typoMicro.font)
            .foregroundStyle(c.encre2.couleur)
            .lineLimit(1)
            .padding(.leading, Jetons.espace2 + Jetons.tailleIcone + Jetons.espace2)
            .padding(.trailing, Jetons.espace2)
            .frame(maxWidth: .infinity, minHeight: Jetons.hauteurControle, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

private struct RangeeDeSuggestion<Valeur: Hashable>: View {
    let trouvee: Suggestions.Trouvee<Valeur>
    let choisie: Bool
    let surlignee: Bool
    var symboleSeul = false
    let surligner: () -> Void
    let choisir: () -> Void
    @Environment(\.couleursSynseria) private var c

    var body: some View {
        let encre = surlignee ? c.texteSurAccent : c.encre
        let symbole = trouvee.proposition.symbole
        HStack(spacing: Jetons.espace2) {
            Image(systemName: "checkmark")
                .font(.system(size: Jetons.diametreMini))
                .foregroundStyle((surlignee ? c.texteSurAccent : c.encre2).couleur)
                .frame(width: Jetons.tailleIcone)
                .opacity(choisie ? 1 : 0)
            if let symbole {
                Image(systemName: symbole)
                    .font(.system(size: Jetons.tailleIcone))
                    .foregroundStyle(encre.couleur)
                    .frame(width: Jetons.tailleIcone)
            }
            // Jamais coupé : au-delà de la place de l'hôte, il passe à la ligne.
            if !symboleSeul || symbole == nil {
                Text(libelle)
                    .foregroundStyle(encre.couleur)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, Jetons.espace1)
            }
            Spacer(minLength: 0)
            if !symboleSeul, !trouvee.proposition.etiquettes.isEmpty {
                HStack(spacing: Jetons.espace1) {
                    ForEach(trouvee.proposition.etiquettes, id: \.self) { Badge(texte: $0, surAccent: surlignee) }
                }
                // Entiers : c'est le libellé qui passe à la ligne, au-delà de la place de l'hôte.
                .fixedSize()
                .padding(.leading, Jetons.espace2)
            }
        }
        .font(Jetons.typoCorps.font)
        .padding(.horizontal, Jetons.espace2)
        .frame(minHeight: Jetons.hauteurControle)
        .background((surlignee ? c.accent : c.accent.voile(0)).couleur, in: .rect(cornerRadius: Jetons.rayon1, style: .circular))
        .contentShape(.rect)
        .onHover { if $0 { surligner() } }
        .onTapGesture(perform: choisir)
        .curseurDeClic(true)
        .help(trouvee.proposition.libelle)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(trouvee.proposition.libelle)
        .accessibilityValue(trouvee.proposition.etiquettes.joined(separator: ", "))
        .accessibilityAddTraits(choisie ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { choisir() }
    }

    /// La saisie sur le fond du choix (`mark`) ; sur la rangée pleine `accent`, un voile de son texte.
    private var libelle: AttributedString {
        let libelle = trouvee.proposition.libelle
        var texte = AttributedString(libelle)
        if let plage = trouvee.plage, let marque = Range(plage, in: texte) {
            texte[marque].backgroundColor = surlignee ? c.texteSurAccent.voile(Jetons.voileTouche).couleur : c.selection.couleur
        }
        return texte
    }
}

/// L'activité (`.spin`) : un anneau de l'encre en voile, un quart d'`accent` qui en fait le tour en
/// `duree-tour`, calculé depuis la date (aucune animation en boucle).

extension View {
    /// La place où s'ouvrent les listes des champs à suggestions, posée à la racine d'une fenêtre,
    /// d'une feuille ou d'un panneau, sous ses couleurs (`couleursSynseria`) : la liste passe
    /// au-dessus de tout, sous son champ, au-dessus s'il manque de place ; un clic hors du champ et
    /// d'elle la ferme. Une feuille reçoit la sienne : l'environnement la traverse, pas la liste.
    public func hoteDesSuggestions() -> some View { modifier(HoteDesSuggestions()) }
}

private struct ListeOuverte {
    let ancre: Anchor<CGRect>
    let hauteur: CGFloat
    let contenu: AnyView
    let fermer: @MainActor () -> Void
}

/// La liste ouverte : une seule dans l'app (`Titulaire.deLaListe`), le clavier n'est qu'à un champ.
private struct CleDeLaListeOuverte: PreferenceKey {
    static var defaultValue: ListeOuverte? { nil }
    static func reduce(value: inout ListeOuverte?, nextValue: () -> ListeOuverte?) {
        if value == nil { value = nextValue() }
    }
}

private struct HoteDesSuggestions: ViewModifier {
    func body(content: Content) -> some View {
        content
            .environment(\.hoteDesSuggestions, true)
            .overlayPreferenceValue(CleDeLaListeOuverte.self) { liste in
                if let liste {
                    GeometryReader { racine in
                        let champ = racine[liste.ancre]
                        ZStack(alignment: .topLeading) {
                            Rectangle().fill(.clear)
                                .contentShape(SaufLeChamp(champ: champ), eoFill: true)
                                .onTapGesture { liste.fermer() }
                            PoseDeLaListe(champ: champ, hauteur: liste.hauteur) { liste.contenu }
                        }
                    }
                }
            }
            // Une racine dans une autre (une rangée hébergée, une bulle) : la liste n'est montrée qu'une fois.
            .transformPreference(CleDeLaListeOuverte.self) { $0 = nil }
    }
}

/// Toute la racine sauf le champ : un clic sur le champ lui reste.
private struct SaufLeChamp: Shape {
    let champ: CGRect

    func path(in rect: CGRect) -> Path {
        var chemin = Path(rect)
        chemin.addRect(champ)
        return chemin
    }
}
