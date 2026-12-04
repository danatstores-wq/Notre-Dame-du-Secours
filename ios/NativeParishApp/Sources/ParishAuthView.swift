import FirebaseAuth
import SwiftUI

struct ParishAuthView: View {
    @EnvironmentObject private var appState: ParishAppState
    @EnvironmentObject private var pushManager: ParishPushManager
    @EnvironmentObject private var backend: ParishBackend
    @Environment(\.dismiss) private var dismiss

    @State private var email = ""
    @State private var password = ""
    @State private var rememberMe = UserDefaults.standard.object(forKey: "parish.auth.rememberMe") as? Bool ?? true
    @State private var isCreatingAccount = false
    @State private var isBusy = false
    @State private var statusMessage = ""

    var body: some View {
        NavigationStack {
            Form {
                if !ParishFirebase.isConfigured {
                    Section {
                        Text(message("firebaseMissing"))
                            .foregroundStyle(.orange)
                    }
                }

                if isCreatingAccount {
                    Section {
                        Text(message("registrationPending"))
                            .foregroundStyle(.orange)
                    }
                } else {
                    Section(message("account")) {
                        TextField(message("email"), text: $email)
                            .textContentType(.emailAddress)
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        SecureField(message("password"), text: $password)
                            .textContentType(.password)
                    }

                    Section {
                        Toggle(message("rememberMe"), isOn: $rememberMe)
                            .tint(ParishPalette.gold)
                        Button(message("login")) {
                            Task { await submit() }
                        }
                        .disabled(isBusy || !ParishFirebase.isConfigured || email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || password.isEmpty)

                        Button(message("forgotPassword")) {
                            Task { await resetPassword() }
                        }
                        .disabled(isBusy || !ParishFirebase.isConfigured || email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }

                Section {
                    Button(isCreatingAccount ? message("haveAccount") : message("needAccount")) {
                        isCreatingAccount.toggle()
                        statusMessage = isCreatingAccount ? message("registrationPending") : ""
                    }
                    .disabled(isBusy || !ParishFirebase.isConfigured)
                }

                if !statusMessage.isEmpty {
                    Section {
                        Text(statusMessage)
                            .foregroundStyle(.secondary)
                    }
                }

                if ParishFirebase.isConfigured && ParishFirebase.auth.currentUser != nil {
                    Section {
                        Button(message("enableNotifications")) {
                            Task { await pushManager.enable(language: appState.language) }
                        }
                        if !pushManager.statusMessage.isEmpty {
                            Text(pushManager.statusMessage).font(.footnote).foregroundStyle(.secondary)
                        }
                        Button(message("signOut"), role: .destructive) {
                            do {
                                try backend.signOut()
                                statusMessage = message("signedOut")
                            } catch {
                                statusMessage = error.localizedDescription
                            }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color(red: 16/255, green: 26/255, blue: 49/255))
            .navigationTitle(message("profile"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(message("close")) { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
        .environment(\.layoutDirection, appState.language.isRightToLeft ? .rightToLeft : .leftToRight)
    }

    private func submit() async {
        guard ParishFirebase.isConfigured else {
            statusMessage = message("firebaseMissing")
            return
        }
        isBusy = true
        defer { isBusy = false }

        guard !isCreatingAccount else {
            statusMessage = message("registrationPending")
            return
        }
        do {
            try await backend.signIn(
                email: email.trimmingCharacters(in: .whitespacesAndNewlines),
                password: password,
                rememberMe: rememberMe
            )
            guard backend.isEmailVerified else {
                try? backend.signOut()
                statusMessage = message("verifyFirst")
                return
            }
            dismiss()
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    private func resetPassword() async {
        let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard ParishFirebase.isConfigured, !cleanEmail.isEmpty else {
            statusMessage = message("enterEmail")
            return
        }
        isBusy = true
        defer { isBusy = false }
        do {
            try await ParishFirebase.auth.sendPasswordReset(withEmail: cleanEmail)
            statusMessage = message("resetSent")
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    private func message(_ key: String) -> String {
        let language = appState.language
        let strings: [String: [ParishLanguage: String]] = [
            "firebaseMissing": [.arabic: "لم يتم إعداد اتصال Firebase لهذا التطبيق بعد.", .english: "Firebase is not configured for this iOS app yet.", .french: "Firebase n’est pas encore configuré pour cette application iOS.", .italian: "Firebase non è ancora configurato per questa app iOS."],
            "registrationPending": [.arabic: "إنشاء الحسابات الجديدة متوقف مؤقتاً إلى أن نعتمد نص سياسة الخصوصية وشروط الاستخدام الخاص بالرعية. يمكنك تسجيل الدخول بحسابك الحالي.", .english: "New account creation remains paused until the parish-approved privacy policy and terms are provided. You can still sign in with an existing account.", .french: "La création de nouveaux comptes reste suspendue jusqu’à la validation de la politique de confidentialité et des conditions de la paroisse. Vous pouvez vous connecter avec un compte existant.", .italian: "La creazione di nuovi account resta sospesa finché non saranno approvate l’informativa sulla privacy e le condizioni della parrocchia. Puoi accedere con un account esistente."],
            "account": [.arabic: "الحساب", .english: "Account", .french: "Compte", .italian: "Account"],
            "email": [.arabic: "البريد الإلكتروني", .english: "Email address", .french: "Adresse e-mail", .italian: "Indirizzo email"],
            "password": [.arabic: "كلمة المرور", .english: "Password", .french: "Mot de passe", .italian: "Password"],
            "rememberMe": [.arabic: "تذكّرني", .english: "Remember me", .french: "Se souvenir de moi", .italian: "Ricordami"],
            "login": [.arabic: "تسجيل الدخول", .english: "Sign in", .french: "Se connecter", .italian: "Accedi"],
            "forgotPassword": [.arabic: "نسيت كلمة المرور؟", .english: "Forgot password?", .french: "Mot de passe oublié ?", .italian: "Password dimenticata?"],
            "enterEmail": [.arabic: "أدخل بريدك الإلكتروني أولاً.", .english: "Enter your email address first.", .french: "Saisissez d’abord votre adresse e-mail.", .italian: "Inserisci prima il tuo indirizzo email."],
            "resetSent": [.arabic: "تم إرسال رابط إعادة تعيين كلمة المرور إلى بريدك الإلكتروني.", .english: "A password reset link has been sent to your email.", .french: "Un lien de réinitialisation du mot de passe a été envoyé à votre adresse e-mail.", .italian: "È stato inviato un link per reimpostare la password al tuo indirizzo email."],
            "haveAccount": [.arabic: "لديك حساب؟ تسجيل الدخول", .english: "Already have an account? Sign in", .french: "Vous avez déjà un compte ? Connectez-vous", .italian: "Hai già un account? Accedi"],
            "needAccount": [.arabic: "إنشاء حساب جديد", .english: "Create a new account", .french: "Créer un nouveau compte", .italian: "Crea un nuovo account"],
            "enableNotifications": [.arabic: "تفعيل الإشعارات", .english: "Enable notifications", .french: "Activer les notifications", .italian: "Attiva le notifiche"],
            "signOut": [.arabic: "تسجيل الخروج", .english: "Sign out", .french: "Se déconnecter", .italian: "Esci"],
            "signedOut": [.arabic: "تم تسجيل الخروج.", .english: "You have signed out.", .french: "Vous êtes déconnecté.", .italian: "Hai effettuato la disconnessione."],
            "verifyFirst": [.arabic: "يرجى تأكيد بريدك الإلكتروني أولاً. تم تسجيل خروجك؛ بعد التأكيد يمكنك تسجيل الدخول.", .english: "Please verify your email first. You have been signed out; sign in again after verification.", .french: "Veuillez d’abord vérifier votre adresse e-mail. Vous avez été déconnecté ; reconnectez-vous après la vérification.", .italian: "Verifica prima il tuo indirizzo email. Hai effettuato la disconnessione; accedi di nuovo dopo la verifica."],
            "profile": [.arabic: "الملف الشخصي", .english: "Profile", .french: "Profil", .italian: "Profilo"],
            "close": [.arabic: "إغلاق", .english: "Close", .french: "Fermer", .italian: "Chiudi"]
        ]
        return strings[key]?[language] ?? strings[key]?[.english] ?? key
    }
}
