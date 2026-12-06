import SwiftUI

struct ParishSettingsView: View {
    let language: ParishLanguage
    @EnvironmentObject private var appState: ParishAppState
    @EnvironmentObject private var backend: ParishBackend
    @Environment(\.dismiss) private var dismiss
    @State private var showingDeleteAccount = false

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
                    Link(word("Privacy Policy", "سياسة الخصوصية", "Politique de confidentialité", "Informativa sulla privacy"),
                         destination: URL(string: "https://danatstores-wq.github.io/Notre-Dame-du-Secours/privacy.html")!)
                    Link(word("Terms of Use", "شروط الاستخدام", "Conditions d’utilisation", "Termini di utilizzo"),
                         destination: URL(string: "https://danatstores-wq.github.io/Notre-Dame-du-Secours/terms.html")!)
                    Link(word("Request account deletion", "طلب حذف الحساب", "Demander la suppression du compte", "Richiedi l’eliminazione dell’account"),
                         destination: URL(string: "https://danatstores-wq.github.io/Notre-Dame-du-Secours/delete-account.html")!)
                    if ParishFirebase.auth.currentUser != nil {
                        Button(role: .destructive) {
                            showingDeleteAccount = true
                        } label: {
                            Text(word("Delete my account", "حذف حسابي", "Supprimer mon compte", "Elimina il mio account"))
                        }
                    }
                } header: {
                    Text(word("About and privacy", "حول التطبيق والخصوصية", "À propos et confidentialité", "Informazioni e privacy"))
                }
            }
            .sheet(isPresented: $showingDeleteAccount) {
                ParishDeleteAccountView(language: language)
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
