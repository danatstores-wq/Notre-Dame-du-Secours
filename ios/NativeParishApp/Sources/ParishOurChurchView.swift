import SwiftUI

// Native counterpart of the Android Our Church, Contact, and Map screens.
struct ParishOurChurchView: View {
    let language: ParishLanguage
    @EnvironmentObject private var backend: ParishBackend
    @State private var selectedPage = 0
    @State private var importantLinks: [[String: Any]] = []
    @State private var linksLoading = false
    @State private var linksError = ""

    private var title: String { localized("Our Church", "كنيستنا", "Notre église", "La nostra chiesa") }
    private var churchName: String { localized("Our Lady of Help Church – Saqiet El Misk", "كنيسة سيّدة المعونات – ساقية المسك", "Église Notre-Dame du Secours – Saqiet El Misk", "Chiesa Nostra Signora del Soccorso – Saqiet El Misk") }
    private var location: String { localized("Saqiet El Misk, Bhersaf area, Metn, Mount Lebanon", "ساقية المسك، نطاق بحرصاف، قضاء المتن، جبل لبنان", "Saqiet El Misk, secteur de Bhersaf, Metn, Mont-Liban", "Saqiet El Misk, zona di Bhersaf, Metn, Monte Libano") }
    private var intro: String { localized("A historic Maronite church dedicated to the Virgin Mary under the title Our Lady of Help, and a place of prayer and faith for the parish community.", "كنيسة مارونية تاريخية مكرّسة للعذراء مريم تحت اسم سيّدة المعونات، وهي بيت صلاة وإيمان لأبناء الرعية.", "Église maronite historique dédiée à la Vierge Marie sous le vocable de Notre-Dame du Secours, lieu de prière et de foi pour la communauté.", "Storica chiesa maronita dedicata alla Vergine Maria con il titolo di Nostra Signora del Soccorso, luogo di preghiera e di fede per la comunità.") }
    private var historyTitle: String { localized("Historical milestones", "محطات تاريخية", "Repères historiques", "Cenni storici") }
    private var milestones: [String] {
        switch language {
        case .arabic:
            return ["1812: شُيّدت الكنيسة في موقع كنيسة مار أنطونيوس.", "1841: كرّسها المطران إلياس محاسب.", "1910: أُزيلت القبة القديمة وأُنشئت القبة الحالية بدعم من أبناء البلدة والمغتربين.", "الربع الأول من القرن العشرين: زُيّن داخل الكنيسة.", "2012: زُيّن السقف بلوحات جدارية من عمل إ. روكّوز، وتضم الكنيسة أيقونات عديدة."]
        case .french:
            return ["1812 : construction à l’emplacement de l’ancienne église Saint-Antoine.", "1841 : consécration par l’évêque Elias Mhaseb.", "1910 : l’ancienne coupole est remplacée par la coupole actuelle grâce aux dons des habitants et de la diaspora.", "Premier quart du XXe siècle : décoration intérieure de l’église.", "2012 : fresques d’I. Roukos sur la voûte ; l’église conserve également de nombreuses icônes."]
        case .italian:
            return ["1812: costruzione sul luogo della precedente chiesa di Sant’Antonio.", "1841: consacrazione da parte del vescovo Elias Mhaseb.", "1910: la vecchia cupola viene sostituita da quella attuale grazie alle offerte degli abitanti e della diaspora.", "Primo quarto del XX secolo: decorazione degli interni.", "2012: affreschi di I. Roukos sulla volta; la chiesa custodisce inoltre numerose icone."]
        case .english:
            return ["1812: The church was built on the site of the former St. Anthony church.", "1841: It was consecrated by Bishop Elias Mhaseb.", "1910: The old dome was replaced by the present dome, supported by residents and the diaspora.", "First quarter of the 20th century: The church interior was decorated.", "2012: The ceiling was decorated with frescoes by I. Roukos; the church also preserves many icons."]
        }
    }
    private var contactNote: String {
        localized("An official parish phone number or email address has not yet been verified. The parish can add confirmed contact details when available.",
                  "لم يتم التحقق بعد من رقم هاتف أو بريد إلكتروني رسمي للرعية. يمكن إضافة بيانات التواصل المؤكدة عند توفرها.",
                  "Aucun numéro de téléphone ou e-mail officiel de la paroisse n’a encore été vérifié. La paroisse pourra ajouter des coordonnées confirmées.",
                  "Non è stato ancora verificato un numero di telefono o un’e-mail ufficiale della parrocchia. La parrocchia potrà aggiungere recapiti confermati.")
    }
    private func localized(_ en: String, _ ar: String, _ fr: String, _ it: String) -> String {
        switch language { case .arabic: return ar; case .french: return fr; case .italian: return it; case .english: return en }
    }

    var body: some View {
        VStack(spacing: 14) {
            Picker("", selection: $selectedPage) {
                Text(localized("Church", "الكنيسة", "Église", "Chiesa")).tag(0)
                Text(localized("Contact", "اتصل بنا", "Contact", "Contatti")).tag(1)
                Text(localized("Map", "الخريطة", "Carte", "Mappa")).tag(2)
                Text(localized("Important Links", "روابط مهمّة", "Liens importants", "Link importanti")).tag(3)
            }
            .pickerStyle(.segmented)
            if selectedPage == 0 {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Image(systemName: "church")
                            .font(.system(size: 48))
                            .foregroundStyle(ParishPalette.gold)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 12)
                        Text(churchName).font(.title3.bold()).foregroundStyle(ParishPalette.gold)
                        Text(location).font(.subheadline).foregroundStyle(ParishPalette.muted)
                        Text(intro).foregroundStyle(.white).lineSpacing(6)
                        Text(historyTitle).font(.headline).foregroundStyle(ParishPalette.gold).padding(.top, 8)
                        ForEach(Array(milestones.enumerated()), id: \.offset) { index, item in
                            HStack(alignment: .top, spacing: 10) {
                                Text("\(index + 1).").foregroundStyle(ParishPalette.gold).fontWeight(.bold)
                                Text(item).foregroundStyle(.white).lineSpacing(4)
                            }
                        }
                        Text(localized("These historical notes are based on published references. The parish may add its own archives and photographs.", "تستند هذه المعلومات التاريخية إلى مراجع منشورة، ويمكن للرعية إضافة وثائقها وصورها.", "Ces informations proviennent de sources historiques publiées. La paroisse pourra ajouter ses archives et photographies.", "Queste informazioni provengono da fonti storiche pubblicate. La parrocchia potrà aggiungere archivi e fotografie."))
                            .font(.caption)
                            .foregroundStyle(ParishPalette.muted)
                            .padding(.top, 8)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(18)
                    .background(ParishPalette.card, in: RoundedRectangle(cornerRadius: 16))
                }
            } else if selectedPage == 1 {
                VStack(alignment: .leading, spacing: 14) {
                    Label(churchName, systemImage: "church")
                        .font(.headline).foregroundStyle(ParishPalette.gold)
                    Text(location).foregroundStyle(.white)
                    Text(contactNote).foregroundStyle(ParishPalette.muted).lineSpacing(5)
                    Link(destination: mapURL) {
                        Label(localized("Open church location in Maps", "افتح موقع الكنيسة على الخرائط", "Ouvrir l’emplacement dans Plans", "Apri la posizione in Mappe"), systemImage: "map")
                    }
                    .tint(ParishPalette.gold)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(18)
                .background(ParishPalette.card, in: RoundedRectangle(cornerRadius: 16))
                Spacer(minLength: 0)
            } else if selectedPage == 2 {
                VStack(alignment: .leading, spacing: 12) {
                    Label(churchName, systemImage: "mappin.and.ellipse")
                        .font(.headline).foregroundStyle(ParishPalette.gold)
                    Text(location).foregroundStyle(.white)
                    Link(destination: mapURL) {
                        Label(localized("Open in Apple Maps", "افتح في خرائط Apple", "Ouvrir dans Plans", "Apri in Mappe"), systemImage: "map.fill")
                            .font(.headline)
                    }
                    .tint(ParishPalette.gold)
                    Link(destination: googleMapsURL) {
                        Label("Google Maps", systemImage: "arrow.up.right.square")
                    }
                    .tint(ParishPalette.gold)
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(18)
                .background(ParishPalette.card, in: RoundedRectangle(cornerRadius: 16))
            } else {
                importantLinksPage
            }
        }
        .padding(.top, 8)
        .environment(\.layoutDirection, language.isRightToLeft ? .rightToLeft : .leftToRight)
    }

    private var importantLinksPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(localized("Trusted Church Websites", "مواقع كنسية موثوقة", "Sites officiels de l’Église", "Siti ufficiali della Chiesa"))
                    .font(.headline)
                    .foregroundStyle(ParishPalette.gold)
                if linksLoading {
                    ProgressView(localized("Loading links…", "جارٍ تحميل الروابط…", "Chargement des liens…", "Caricamento link…"))
                        .tint(ParishPalette.gold)
                } else if !linksError.isEmpty {
                    Text(localized("Important links could not be loaded. Please try again later.", "تعذّر تحميل الروابط المهمة. يرجى المحاولة لاحقاً.", "Impossible de charger les liens importants. Réessayez plus tard.", "Impossibile caricare i link importanti. Riprova più tardi."))
                        .foregroundStyle(ParishPalette.muted)
                } else if importantLinks.isEmpty {
                    Text(localized("No important links are available yet.", "لا توجد روابط مهمة متاحة حالياً.", "Aucun lien important n’est disponible pour le moment.", "Nessun link importante disponibile al momento."))
                        .foregroundStyle(ParishPalette.muted)
                } else {
                    ForEach(Array(importantLinks.enumerated()), id: \.offset) { entry in
                        if let url = importantLinkURL(entry.element) {
                            Link(destination: url) {
                                HStack(spacing: 12) {
                                    Text(importantLinkTitle(entry.element))
                                        .foregroundStyle(.white)
                                        .multilineTextAlignment(.leading)
                                    Spacer(minLength: 4)
                                    Image(systemName: "arrow.up.right.square")
                                        .foregroundStyle(ParishPalette.gold)
                                }
                                .padding(14)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(ParishPalette.card, in: RoundedRectangle(cornerRadius: 12))
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
        }
        .task { await loadImportantLinks() }
    }

    @MainActor
    private func loadImportantLinks() async {
        linksLoading = true
        linksError = ""
        defer { linksLoading = false }
        do {
            guard let json = try await backend.loadSiteContent(key: "importantLinks"),
                  let data = json.data(using: .utf8),
                  let payload = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                importantLinks = []
                return
            }
            importantLinks = (payload["links"] as? [[String: Any]] ?? [])
                .filter { $0["enabled"] as? Bool != false }
                .sorted { ($0["order"] as? Int ?? 0) < ($1["order"] as? Int ?? 0) }
        } catch {
            linksError = error.localizedDescription
        }
    }

    private func importantLinkTitle(_ item: [String: Any]) -> String {
        if let titles = item["title"] as? [String: Any] {
            return titles[language.rawValue] as? String
                ?? titles["en"] as? String
                ?? item["id"] as? String
                ?? "Website"
        }
        return item["title"] as? String ?? item["id"] as? String ?? "Website"
    }

    private func importantLinkURL(_ item: [String: Any]) -> URL? {
        let urls = item["urls"] as? [String: Any] ?? [:]
        let raw = urls[language.rawValue] as? String
            ?? urls["en"] as? String
            ?? item["url"] as? String
            ?? ""
        guard let url = URL(string: raw),
              url.scheme?.lowercased() == "https",
              url.host != nil,
              url.user == nil,
              url.password == nil else { return nil }
        return url
    }

    private var mapURL: URL { URL(string: "https://maps.apple.com/?q=Saydet+El+Maounet+Church+Saqiet+El+Misk+Bharsaf+Lebanon")! }
    private var googleMapsURL: URL { URL(string: "https://www.google.com/maps/search/?api=1&query=Saydet+El+Maounet+Church+Saqiet+El+Misk+Bharsaf+Lebanon")! }
}
