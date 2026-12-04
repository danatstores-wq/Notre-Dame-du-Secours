import SwiftUI

struct ParishSettingsView: View {
    let language: ParishLanguage
    @EnvironmentObject private var appState: ParishAppState
    @Environment(\.dismiss) private var dismiss

    private func word(_ en: String, _ ar: String, _ fr: String, _ it: String) -> String {
        switch language {
        case .arabic: return ar
        case .french: return fr
        case .italian: return it
        case .english: return en
        }
    }

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "—"
        return "\(version) (\(build))"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(ParishTextSize.allCases) { size in
                        Button {
                            appState.textSize = size
                        } label: {
                            HStack {
                                Text(label(for: size))
                                    .foregroundStyle(.primary)
                                Spacer()
                                if appState.textSize == size {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(ParishPalette.gold)
                                        .fontWeight(.semibold)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    Text(word("Text size", "حجم النص", "Taille du texte", "Dimensione del testo"))
                } footer: {
                    Text(word(
                        "Adjusts text that supports the iOS accessibility text-size setting. Some fixed-layout elements may not change size.",
                        "يضبط حجم النصوص التي تدعم إعدادات تسهيلات الاستخدام في iOS. قد لا يتغير حجم بعض العناصر ذات التنسيق الثابت.",
                        "Ajuste les textes compatibles avec le réglage d’accessibilité iOS. Certains éléments à taille fixe peuvent ne pas changer.",
                        "Regola i testi compatibili con l’impostazione di accessibilità iOS. Alcuni elementi a dimensione fissa potrebbero non cambiare."
                    ))
                }

                Section {
                    LabeledContent(
                        word("App version", "إصدار التطبيق", "Version de l’application", "Versione app"),
                        value: appVersion
                    )
                    VStack(alignment: .leading, spacing: 8) {
                        Text(word("Privacy information", "معلومات الخصوصية", "Informations sur la confidentialité", "Informazioni sulla privacy"))
                            .font(.subheadline.weight(.semibold))
                        Text(word(
                            "The parish privacy policy and terms have not yet been approved and published. New account registration remains disabled until the parish provides the approved documents. Existing sign-in remains available.",
                            "لم تعتمد الرعية بعد سياسة الخصوصية وشروط الاستخدام ولم تنشرهما. سيبقى إنشاء الحسابات الجديدة معطلاً إلى حين توفير المستندات المعتمدة من الرعية. يظل تسجيل الدخول إلى الحسابات الحالية متاحاً.",
                            "La politique de confidentialité et les conditions de la paroisse n’ont pas encore été approuvées ni publiées. La création de nouveaux comptes reste désactivée jusqu’à leur approbation. La connexion aux comptes existants reste disponible.",
                            "L’informativa sulla privacy e i termini della parrocchia non sono ancora stati approvati e pubblicati. La registrazione di nuovi account resta disattivata fino all’approvazione dei documenti. L’accesso agli account esistenti rimane disponibile."
                        ))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text(word("About and privacy", "حول التطبيق والخصوصية", "À propos et confidentialité", "Informazioni e privacy"))
                }
            }
            .scrollContentBackground(.hidden)
            .background(ParishPalette.background)
            .navigationTitle(word("App settings", "إعدادات التطبيق", "Paramètres de l’application", "Impostazioni app"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(word("Done", "تم", "Terminé", "Fine")) { dismiss() }
                        .tint(ParishPalette.gold)
                }
            }
        }
        .preferredColorScheme(.dark)
        .environment(\.layoutDirection, language.isRightToLeft ? .rightToLeft : .leftToRight)
    }

    private func label(for size: ParishTextSize) -> String {
        switch size {
        case .small:
            return word("Small", "صغير", "Petit", "Piccolo")
        case .normal:
            return word("Normal", "عادي", "Normal", "Normale")
        case .large:
            return word("Large", "كبير", "Grand", "Grande")
        }
    }
}
