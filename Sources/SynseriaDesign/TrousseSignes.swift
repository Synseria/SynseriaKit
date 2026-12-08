// Engendré par Synseria-Design — jamais édité à la main : https://github.com/Synseria/SynseriaKit
import SwiftUI

// Ce que la trousse affiche sans qu'on le règle : touche, badge, alerte, infobulle, activité.

// MARK: - La touche

/// Une touche de clavier (`.key`) : la fenêtre, un filet, `rayon-0`, en micro de `police-code`, de
/// `diametre-rond` au moins ; sur un bouton plein, un voile de son texte, le filet transparent (il
/// compte dans la largeur).
public struct ToucheDeClavier: View {
    public let touche: String
    /// Posée sur un bouton plein (principal, destructif) : elle prend la couleur de son texte.
    public var surUnPlein = false
    /// Une combinaison que le système refuse : en couleur d'attention, barrée.
    public var refusee = false

    public init(touche: String, surUnPlein: Bool = false, refusee: Bool = false) {
        self.touche = touche
        self.surUnPlein = surUnPlein
        self.refusee = refusee
    }
    @Environment(\.couleursSynseria) private var c

    private static let typo = Jetons.Typo(graisse: Jetons.typoMicro.graisse, taille: Jetons.typoMicro.taille,
                                          interligne: Jetons.typoMicro.interligne, police: .code)

    public var body: some View {
        if surUnPlein {
            Text(touche)
                .font(Self.typo.font)
                .padding(.horizontal, Jetons.espace1 + Jetons.epaisseurFilet)
                .frame(minWidth: Jetons.diametreRond, minHeight: Jetons.diametreRond)
                .background(.foreground.opacity(Jetons.voileTouche), in: .rect(cornerRadius: Jetons.rayon0, style: .circular))
        } else {
            Text(touche)
                .font(Self.typo.font)
                .strikethrough(refusee, color: c.avertissement.couleur)
                .foregroundStyle((refusee ? c.avertissement : c.encre2).couleur)
                .padding(.horizontal, Jetons.espace1 + Jetons.epaisseurFilet)
                .frame(minWidth: Jetons.diametreRond, minHeight: Jetons.diametreRond)
                .background(c.fondFenetre.couleur, in: .rect(cornerRadius: Jetons.rayon0, style: .circular))
                .overlay { RoundedRectangle(cornerRadius: Jetons.rayon0, style: .circular).strokeBorder(c.filet.couleur, lineWidth: Jetons.epaisseurFilet) }
        }
    }
}

public struct RoueDActivite: View {
    public init() {}

    @Environment(\.couleursSynseria) private var c
    /// Le trait de `.spin` et son voile.
    private static let trait: CGFloat = 2
    private static let voile = 0.14

    public var body: some View {
        TimelineView(.animation) { contexte in
            let tour = contexte.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: Jetons.dureeTour) / Jetons.dureeTour
            ZStack {
                Circle().strokeBorder(c.encre.voile(Self.voile).couleur, lineWidth: Self.trait)
                Circle().inset(by: Self.trait / 2).trim(from: 0, to: 0.25)
                    .stroke(c.accent.couleur, lineWidth: Self.trait)
                    .rotationEffect(.degrees(tour * 360 - 90))
            }
            .frame(width: Jetons.diametreRond, height: Jetons.diametreRond)
        }
    }
}

// MARK: - Jauge

/// Une jauge (`.jg`) : une mesure contre son plafond, pleine de sa teinte sur une piste de `hauteur-piste` ;
/// la part portée par d'autres en tirets, l'avertissement au-delà du plafond. Muette pour VoiceOver : le
/// compte posé à côté la dit.
public struct Jauge: View {
    /** Mesure, en unités du plafond **/
    public let mesure: Double
    /** Plafond : la jauge pleine **/
    public let plafond: Double
    /** Part de la mesure qui est à soi, le reste en tirets ; nil : toute la mesure **/
    public var propre: Double?
    /** Teinte du plein, celle de ce qu'on mesure ; nil : l'accent **/
    public var teinte: Color?
    /** Avertissement en deçà du plafond (une règle enfreinte) ; au-delà, il est d'office **/
    public var alerte: Bool

    public init(mesure: Double, plafond: Double, propre: Double? = nil, teinte: Color? = nil, alerte: Bool = false) {
        self.mesure = mesure
        self.plafond = plafond
        self.propre = propre
        self.teinte = teinte
        self.alerte = alerte
    }
    @Environment(\.couleursSynseria) private var c

    /** Tiret et jour des tirets (`.jg .autres`) **/
    private static let (tiret, jour): (CGFloat, CGFloat) = (3, 2)

    /** Avertissement : imposé ou au-delà du plafond **/
    public var enAlerte: Bool { alerte || mesure > plafond }

    public var body: some View {
        let couleur = enAlerte ? c.avertissement.couleur : teinte ?? c.accent.couleur
        // Piste en fenêtre et filet : le vide se lit sur une carte comme sur une plaque.
        Capsule()
            .fill(c.fondFenetre.couleur)
            .overlay { Capsule().strokeBorder(c.filet.couleur, lineWidth: Jetons.epaisseurFilet) }
            .overlay(alignment: .leading) {
                GeometryReader { cadre in
                    let total = Self.largeur(mesure, plafond: plafond, dans: cadre.size)
                    let soi = Self.largeur(min(propre ?? mesure, mesure), plafond: plafond, dans: cadre.size)
                    ZStack(alignment: .leading) {
                        // Les tirets partent du bord : la part propre les couvre.
                        if total > soi {
                            Self.tirets(sur: total, hauteur: cadre.size.height).fill(couleur).clipShape(.capsule).frame(width: total)
                        }
                        Capsule().fill(couleur).frame(width: soi)
                    }
                }
            }
            .frame(height: Jetons.hauteurPiste)
            .accessibilityHidden(true)
    }

    /**
     * Largeur d'une part - Nulle pour une mesure nulle ; sinon au moins un point de la piste, au plus la piste
     */
    public static func largeur(_ part: Double, plafond: Double, dans taille: CGSize) -> CGFloat {
        //Mesure nulle : rien
        guard part > 0 else { return 0 }

        //Retour de la part bornée à la piste
        let ratio = plafond > 0 ? min(1, part / plafond) : 1
        return max(taille.height, taille.width * ratio)
    }

    /**
     * Tirets sur une largeur - Des barres de toute la hauteur, `tiret` sur `tiret + jour`, depuis le bord
     */
    private static func tirets(sur largeur: CGFloat, hauteur: CGFloat) -> Path {
        Path { trace in
            for x in stride(from: 0, to: largeur, by: tiret + jour) {
                trace.addRect(CGRect(x: x, y: 0, width: min(tiret, largeur - x), height: hauteur))
            }
        }
    }
}

// MARK: - Badge, alerte, infobulle

/// La couleur qui teinte un badge ou une alerte (`.ton-*`).
public enum Ton: Hashable, Sendable {
    case neutre, accent, danger, succes, avertissement, info

    public func rvb(_ c: Jetons.Couleurs) -> Jetons.RVB {
        switch self {
        case .neutre: c.encre2
        case .accent: c.accent
        case .danger: c.danger
        case .succes: c.succes
        case .avertissement: c.avertissement
        case .info: c.info
        }
    }
}

/// Un badge (`.bdg`) : une pilule de `hauteur-case` en micro, teintée de son ton ; un point devant,
/// une croix pour le retirer, au besoin. Posé sur un plein accent (une rangée surlignée,
/// `surAccent`), il se teinte du texte sur accent, seul lisible là (`.bdg.sa`).
public struct Badge: View {
    public let texte: String
    public var ton: Ton = .neutre
    public var point = false
    /// Le badge se retire (une étiquette posée) ; son libellé d'accessibilité.
    public var retirer: (titre: String, action: () -> Void)?
    public var surAccent = false

    public init(texte: String, ton: Ton = .neutre, point: Bool = false, retirer: (titre: String, action: () -> Void)? = nil,
                surAccent: Bool = false) {
        self.texte = texte
        self.ton = ton
        self.point = point
        self.retirer = retirer
        self.surAccent = surAccent
    }
    @Environment(\.couleursSynseria) private var c

    /// `.bdg` : le fond à 14 %, le filet à 28 %, le texte à 70 % du ton dans l'encre.
    private static let (partFond, partFilet, partTexte) = (0.14, 0.28, 0.7)

    public var body: some View {
        let ton = surAccent ? c.texteSurAccent : ton.rvb(c)
        let encre = surAccent ? ton : Jetons.Octets.melange(Jetons.Octets(c.encre.hex), Jetons.Octets(ton.hex), Self.partTexte).rvb
        HStack(spacing: Jetons.espace1) {
            if point { Circle().fill(ton.couleur).frame(width: Jetons.espace2, height: Jetons.espace2) }
            Text(texte).lineLimit(1).fixedSize()
            if let retirer {
                Button(action: retirer.action) {
                    Image(systemName: "xmark").font(.system(size: Jetons.diametreMini * 0.6, weight: .bold))
                        .frame(width: Jetons.diametreMini, height: Jetons.diametreMini)
                        .contentShape(.circle)
                }
                .buttonStyle(.plain)
                .curseurDeClic(true)
                .accessibilityLabel(retirer.titre)
            }
        }
        .font(Jetons.typoMicro.font)
        .foregroundStyle(encre.couleur)
        .padding(.horizontal, Jetons.espace2 + Jetons.epaisseurFilet)
        .frame(height: Jetons.hauteurCase)
        .background(ton.voile(Self.partFond).couleur, in: .capsule)
        .overlay { Capsule().strokeBorder(ton.voile(Self.partFilet).couleur, lineWidth: Jetons.epaisseurFilet) }
    }
}

/// Une alerte (`.al`) : le symbole du ton, un titre, une ligne de détail au besoin, un geste
/// tertiaire au bout. Le détail dit le fait, jamais un mode d'emploi.
public struct Alerte: View {
    public let ton: Ton
    public let symbole: String
    public let titre: String
    public var detail: String?
    public var geste: (titre: String, action: () -> Void)?

    public init(ton: Ton, symbole: String, titre: String, detail: String? = nil, geste: (titre: String, action: () -> Void)? = nil) {
        self.ton = ton
        self.symbole = symbole
        self.titre = titre
        self.detail = detail
        self.geste = geste
    }
    @Environment(\.couleursSynseria) private var c

    /// `.al` : le fond à 12 % du ton dans la plaque, le filet à 35 %.
    private static let (partFond, partFilet) = (0.12, 0.35)

    public var body: some View {
        let ton = ton.rvb(c)
        let forme = RoundedRectangle(cornerRadius: Jetons.rayon2, style: .circular)
        HStack(alignment: .top, spacing: Jetons.espace3) {
            Image(systemName: symbole)
                .font(.system(size: Jetons.tailleIcone))
                .foregroundStyle(ton.couleur)
                .frame(width: Jetons.tailleIcone, height: Jetons.typoTitreCarte.interligne)
            VStack(alignment: .leading, spacing: 0) {
                Text(titre).font(Jetons.typoTitreCarte.font).foregroundStyle(c.encre.couleur)
                if let detail { Text(detail).font(Jetons.typoMeta.font).foregroundStyle(c.encre2.couleur) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let geste { Button(geste.titre, action: geste.action).buttonStyle(BoutonTertiaire()) }
        }
        .padding(Jetons.espace3)
        .background(Jetons.Octets.melange(Jetons.Octets(c.plaque.hex), Jetons.Octets(ton.hex), Self.partFond).rvb.couleur, in: forme)
        .overlay { forme.strokeBorder(ton.voile(Self.partFilet).couleur, lineWidth: Jetons.epaisseurFilet) }
    }
}

/// Une infobulle dessinée (`.tip`) : l'encre en fond, la fenêtre en texte, ses touches au bout, sa
/// pointe dessous. L'aide d'un contrôle passe par `.help` ; celle-ci sert là où il faut la montrer
/// (une capture, un premier pas).
public struct Infobulle: View {
    public let texte: String
    public var touches: [String] = []

    public init(texte: String, touches: [String] = []) {
        self.texte = texte
        self.touches = touches
    }
    @Environment(\.couleursSynseria) private var c

    public var body: some View {
        HStack(spacing: Jetons.espace2) {
            Text(texte)
            if !touches.isEmpty {
                HStack(spacing: Jetons.espace1) {
                    ForEach(Array(touches.enumerated()), id: \.offset) { _, touche in
                        Text(touche)
                            .font(Jetons.Typo(graisse: Jetons.typoMicro.graisse, taille: Jetons.typoMicro.taille,
                                              interligne: Jetons.typoMicro.interligne, police: .code).font)
                            .padding(.horizontal, Jetons.espace1)
                            .frame(minWidth: Jetons.diametreRond, minHeight: Jetons.diametreRond)
                            .overlay {
                                RoundedRectangle(cornerRadius: Jetons.rayon0, style: .circular)
                                    .strokeBorder(c.fondFenetre.voile(0.4).couleur, lineWidth: Jetons.epaisseurFilet)
                            }
                    }
                }
            }
        }
        .font(Jetons.typoMeta.font)
        .foregroundStyle(c.fondFenetre.couleur)
        .padding(.vertical, Jetons.espace1)
        .padding(.horizontal, Jetons.espace2)
        .background(c.encre.couleur, in: .rect(cornerRadius: Jetons.rayon1, style: .circular))
        .overlay(alignment: .bottom) {
            Rectangle().fill(c.encre.couleur)
                .frame(width: Jetons.espace2, height: Jetons.espace2)
                .rotationEffect(.degrees(45))
                .offset(y: Jetons.espace1)
        }
    }
}
