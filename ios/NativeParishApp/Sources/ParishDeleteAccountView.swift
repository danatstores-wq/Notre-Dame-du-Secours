import SwiftUI

struct ParishDeleteAccountView: View {
    let language: ParishLanguage
    @EnvironmentObject private var backend: ParishBackend
    @EnvironmentObject private var favoritesStore: ParishFavoritesStore
    @Environment(\.dismiss) private var dismiss

    @State private var password = ""
    @State private var isDeleting = false
    @State private var showDeleteConfirmation = false
    @State private var errorMessage = ""

    private func word(_ en: String, _ ar: String, _ fr: String, _ it: String) -> String {
        switch language {
        case .arabic: return ar
        case .french: return fr
        case .italian: return it
        case .english: return en
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(word(
                        "Deleting your account is permanent. Your profile, prayer requests, notification history, registered devices, saved favorites and personal reminders will be deleted. Shared parish content such as Mass schedules, announcements, prayers and parish media will remain available.",
                        "حذف الحساب نهائي. سيتم حذف ملفك الشخصي وطلبات صلاتك وسجل الإشعارات والأجهزة المسجلة والصلوات المفضلة والتذكيرات الشخصية. ستبقى محتويات الرعية المشتركة، مثل مواعيد القداديس والإعلانات والصلوات ووسائط الرعية، متاحة.",
                        "La suppression du compte est définitive. Votre profil, vos intentions de prière, l’historique des notifications, les appareils enregistrés, les favoris et les rappels personnels seront supprimés. Les contenus partagés de la paroisse, comme les horaires des messes, les annonces, les prières et les médias, resteront disponibles.",
                        "L’eliminazione dell’account è definitiva. Il profilo, le richieste di preghiera, la cronologia delle notifiche, i dispositivi registrati, i preferiti e i promemoria personali verranno eliminati. I contenuti parrocchiali condivisi, come gli orari delle Messe, gli avvisi, le preghiere e i media, resteranno disponibili."
                    ))
                    .font(.footnote)
                    .fixedSize(horizontal: false, vertical: true)
                }

                Section(word("Confirm your identity", "تأكيد هويتك", "Confirmez votre identité", "Conferma la tua identità")) {
                    if let email = backend.email {
                        LabeledContent(word("Account", "الحساب", "Compte", "Account"), value: email)
                    }
                    SecureField(word("Current password", "كلمة المرور الحالية", "Mot de passe actuel", "Password attuale"), text: $password)
                        .textContentType(.password)
                    Text(word(
                        "Enter your password to reauthenticate before deletion.",
                        "أدخل كلمة المرور لإعادة التحقق من هويتك قبل الحذف.",
                        "Saisissez votre mot de passe pour confirmer votre identité avant la suppression.",
                        "Inserisci la password per verificare nuovamente la tua identità prima dell’eliminazione."
                    ))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }

                Section {
                    Button(role: .destructive) {
                        showDeleteConfirmation = true
                    } label: {
                        HStack {
                            Spacer()
                            if isDeleting { ProgressView() }
                            Text(word("Permanently delete my account", "حذف حسابي نهائياً", "Supprimer définitivement mon compte", "Elimina definitivamente il mio account"))
                            Spacer()
                        }
                    }
                    .disabled(isDeleting || password.isEmpty || backend.email == nil)
                }
            }
            .scrollContentBackground(.hidden)
            .background(ParishPalette.background)
            .navigationTitle(word("Delete account", "حذف الحساب", "Supprimer le compte", "Elimina account"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(word("Cancel", "إلغاء", "Annuler", "Annulla")) { dismiss() }
                        .disabled(isDeleting)
                }
            }
            .confirmationDialog(
                word("Delete your account permanently?", "هل تريد حذف حسابك نهائياً؟", "Supprimer définitivement votre compte ?", "Eliminare definitivamente il tuo account?"),
                isPresented: $showDeleteConfirmation,
                titleVisibility: .visible
            ) {
                Button(word("Permanently delete my account", "حذف حسابي نهائياً", "Supprimer définitivement mon compte", "Elimina definitivamente il mio account"), role: .destructive) {
                    Task { await deleteAccount() }
                }
                Button(word("Cancel", "إلغاء", "Annuler", "Annulla"), role: .cancel) { }
            } message: {
                Text(word(
                    "This action cannot be undone. Your personal account data will be deleted.",
                    "لا يمكن التراجع عن هذا الإجراء. سيتم حذف بيانات حسابك الشخصية.",
                    "Cette action est irréversible. Les données personnelles de votre compte seront supprimées.",
                    "Questa azione è irreversibile. I dati personali del tuo account verranno eliminati."
                ))
            }
            .alert(word("Account deletion failed", "تعذّر حذف الحساب", "Échec de la suppression", "Eliminazione non riuscita"), isPresented: Binding(
                get: { !errorMessage.isEmpty },
                set: { if !$0 { errorMessage = "" } }
            )) {
                Button(word("OK", "حسناً", "OK", "OK"), role: .cancel) { errorMessage = "" }
            } message: {
                Text(errorMessage)
            }
        }
        .preferredColorScheme(.dark)
        .environment(\.layoutDirection, language.isRightToLeft ? .rightToLeft : .leftToRight)
    }

    @MainActor
    private func deleteAccount() async {
        isDeleting = true
        defer { isDeleting = false }
        do {
            try await backend.deleteMyAccount(password: password)
            favoritesStore.clear()
            await ParishLocalReminderStore.clearForAccountDeletion()
            dismiss()
        } catch let error as ParishBackendError {
            if case .accountDeletionIncomplete = error {
                errorMessage = word(
                    "Deletion could not be completed. Some personal records may already have been deleted. Sign in again if needed and retry. If it still fails, contact the parish.",
                    "تعذّر إكمال الحذف. قد تكون بعض السجلات الشخصية قد حُذفت بالفعل. سجّل الدخول مجدداً عند الحاجة وحاول مرة أخرى. إذا استمرت المشكلة، تواصل مع الرعية.",
                    "La suppression n’a pas pu être terminée. Certaines données personnelles ont peut-être déjà été supprimées. Reconnectez-vous si nécessaire et réessayez. Si le problème persiste, contactez la paroisse.",
                    "Non è stato possibile completare l’eliminazione. Alcuni dati personali potrebbero essere già stati eliminati. Accedi di nuovo se necessario e riprova. Se il problema persiste, contatta la parrocchia."
                )
            } else {
                errorMessage = word(
                    "We couldn't delete your account. Check your password and internet connection, then try again.",
                    "تعذّر حذف حسابك. تحقق من كلمة المرور واتصال الإنترنت ثم حاول مجدداً.",
                    "Nous n’avons pas pu supprimer votre compte. Vérifiez votre mot de passe et votre connexion Internet, puis réessayez.",
                    "Non è stato possibile eliminare il tuo account. Controlla la password e la connessione Internet, quindi riprova."
                )
            }
        } catch {
            errorMessage = word(
                "We couldn't complete account deletion. Check your internet connection and try again.",
                "تعذّر إكمال حذف الحساب. تحقق من اتصال الإنترنت وحاول مجدداً.",
                "Nous n’avons pas pu terminer la suppression du compte. Vérifiez votre connexion Internet et réessayez.",
                "Non è stato possibile completare l’eliminazione dell’account. Controlla la connessione Internet e riprova."
            )
        }
    }
}
