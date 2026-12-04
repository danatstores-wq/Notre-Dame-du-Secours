import SwiftUI

private struct ParishNotificationPreferenceRow: Identifiable {
    let id: String
    let label: String
}

struct ParishNotificationSettingsView: View {
    let language: ParishLanguage
    @EnvironmentObject private var backend: ParishBackend
    @EnvironmentObject private var pushManager: ParishPushManager
    @Environment(\.dismiss) private var dismiss
    @State private var preferences: [String: Bool] = [
        "announcements": true, "massSchedule": true, "parishLife": false,
        "prayerReplies": true, "reminders": true
    ]
    @State private var status = ""
    @State private var isLoading = true
    @State private var isSaving = false

    private var title: String { word("Notification settings", "إعدادات الإشعارات", "Paramètres des notifications", "Impostazioni notifiche") }
    private func word(_ en: String, _ ar: String, _ fr: String, _ it: String) -> String {
        switch language { case .arabic: return ar; case .french: return fr; case .italian: return it; case .english: return en }
    }
    private var rows: [ParishNotificationPreferenceRow] {
        [
            ParishNotificationPreferenceRow(id: "announcements", label: word("Priest announcements", "إعلانات كاهن الرعية", "Annonces du curé", "Avvisi del parroco")),
            ParishNotificationPreferenceRow(id: "massSchedule", label: word("Mass schedule updates", "تحديثات مواعيد القداديس", "Mises à jour des horaires des messes", "Aggiornamenti degli orari delle Messe")),
            ParishNotificationPreferenceRow(id: "parishLife", label: word("Parish life, activities and videos", "حياة الرعية والنشاطات والفيديوهات", "Vie paroissiale, activités et vidéos", "Vita parrocchiale, attività e video")),
            ParishNotificationPreferenceRow(id: "prayerReplies", label: word("Replies to prayer requests", "الردود على طلبات الصلاة", "Réponses aux intentions de prière", "Risposte alle intenzioni di preghiera")),
            ParishNotificationPreferenceRow(id: "reminders", label: word("Personal reminders", "التذكيرات الشخصية", "Rappels personnels", "Promemoria personali"))
        ]
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(rows) { row in
                        Toggle(row.label, isOn: binding(for: row.id))
                            .tint(ParishPalette.gold)
                    }
                } header: {
                    Text(word("Choose the notifications you want", "اختر الإشعارات التي تريد تلقيها", "Choisissez les notifications à recevoir", "Scegli quali notifiche ricevere"))
                } footer: {
                    Text(word("Your choices are saved on this device. Sign in with a verified account to sync parish notification preferences across your registered devices. Reminders are stored locally.", "تُحفظ اختياراتك على هذا الجهاز. سجّل الدخول بحساب موثّق لمزامنة تفضيلات إشعارات الرعية مع أجهزتك المسجّلة. التذكيرات محفوظة محلياً.", "Vos choix sont enregistrés sur cet appareil. Connectez-vous avec un compte vérifié pour synchroniser les préférences sur vos appareils enregistrés. Les rappels restent locaux.", "Le scelte vengono salvate su questo dispositivo. Accedi con un account verificato per sincronizzare le preferenze sui dispositivi registrati. I promemoria restano locali."))
                }

                Section {
                    Button {
                        Task { await enableNotifications() }
                    } label: {
                        HStack {
                            Image(systemName: "bell.badge")
                            Text(word("Enable phone notifications", "تفعيل إشعارات الهاتف", "Activer les notifications du téléphone", "Attiva le notifiche del telefono"))
                            Spacer()
                            if pushManager.isRegistered {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(ParishPalette.gold)
                            }
                        }
                    }
                    .disabled(backend.email == nil)
                    if backend.email == nil {
                        Text(word("Sign in first to register this device for parish notifications.", "سجّل الدخول أولاً لتسجيل هذا الجهاز لإشعارات الرعية.", "Connectez-vous d’abord pour enregistrer cet appareil.", "Accedi prima per registrare questo dispositivo."))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    if !pushManager.statusMessage.isEmpty {
                        Text(pushManager.statusMessage)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text(word("Phone notifications", "إشعارات الهاتف", "Notifications du téléphone", "Notifiche del telefono"))
                }

                if !status.isEmpty {
                    Section { Text(status).font(.footnote).foregroundStyle(.secondary) }
                }

                Section {
                    Button {
                        Task { await save() }
                    } label: {
                        HStack {
                            Spacer()
                            if isSaving { ProgressView().tint(ParishPalette.background) }
                            Text(isSaving ? word("Saving…", "جارٍ الحفظ…", "Enregistrement…", "Salvataggio…") :
                                 word("Save preferences", "حفظ التفضيلات", "Enregistrer les préférences", "Salva preferenze"))
                                .fontWeight(.semibold)
                            Spacer()
                        }
                    }
                    .disabled(isSaving || isLoading)
                    .listRowBackground(ParishPalette.gold)
                    .foregroundStyle(ParishPalette.background)
                }
            }
            .scrollContentBackground(.hidden)
            .background(ParishPalette.background)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(word("Done", "إغلاق", "Fermer", "Chiudi")) { dismiss() }
                        .tint(ParishPalette.gold)
                }
            }
            .task { await load() }
        }
        .preferredColorScheme(.dark)
        .environment(\.layoutDirection, language.isRightToLeft ? .rightToLeft : .leftToRight)
    }

    private func binding(for key: String) -> Binding<Bool> {
        Binding(
            get: { preferences[key] ?? false },
            set: { preferences[key] = $0 }
        )
    }

    @MainActor
    private func load() async {
        isLoading = true
        defer { isLoading = false }
        if let local = UserDefaults.standard.dictionary(forKey: "parish.notificationPreferences") as? [String: Bool] {
            preferences.merge(local) { _, new in new }
        }
        guard backend.email != nil else { return }
        do {
            let remote = try await backend.loadNotificationPreferences()
            preferences.merge(remote) { _, new in new }
            UserDefaults.standard.set(preferences, forKey: "parish.notificationPreferences")
        } catch {
            status = error.localizedDescription
        }
    }

    @MainActor
    private func save() async {
        isSaving = true
        defer { isSaving = false }
        UserDefaults.standard.set(preferences, forKey: "parish.notificationPreferences")
        if preferences["reminders"] == false {
            await ParishLocalReminderStore.cancelAll()
        }
        guard backend.email != nil else {
            status = word("Saved on this device. Sign in to sync these choices.", "حُفظت على هذا الجهاز. سجّل الدخول لمزامنة التفضيلات.", "Enregistré sur cet appareil. Connectez-vous pour synchroniser.", "Salvato su questo dispositivo. Accedi per sincronizzare.")
            return
        }
        do {
            try await backend.saveNotificationPreferences(preferences, language: language)
            status = word("Preferences saved and synced to your registered devices.", "تم حفظ التفضيلات ومزامنتها مع أجهزتك المسجّلة.", "Préférences enregistrées et synchronisées avec vos appareils.", "Preferenze salvate e sincronizzate sui tuoi dispositivi.")
        } catch {
            status = error.localizedDescription
        }
    }

    @MainActor
    private func enableNotifications() async {
        await pushManager.enable(language: language)
    }
}
