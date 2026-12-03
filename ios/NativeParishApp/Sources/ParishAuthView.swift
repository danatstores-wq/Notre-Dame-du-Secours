import FirebaseAuth
import SwiftUI

struct ParishAuthView: View {
    @EnvironmentObject private var appState: ParishAppState
    @EnvironmentObject private var pushManager: ParishPushManager
    @Environment(\.dismiss) private var dismiss

    @State private var email = ""
    @State private var password = ""
    @State private var displayName = ""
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
                        Button(message("login")) {
                            Task { await submit() }
                        }
                        .disabled(isBusy || !ParishFirebase.isConfigured || email.isEmpty || password.isEmpty)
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
                                try ParishFirebase.auth.signOut()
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
            let result = try await ParishFirebase.auth.signIn(
                withEmail: email.trimmingCharacters(in: .whitespacesAndNewlines),
                password: password
            )
            try await result.user.reload()
            guard ParishFirebase.auth.currentUser?.isEmailVerified == true else {
                statusMessage = message("verifyFirst")
                return
            }
            dismiss()
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    private func message(_ key: String) -> String {
        let language = appState.language
        let strings: [String: [ParishLanguage: String]] = [
            "firebaseMissing": [.arabic: "لم يتم إعداد اتصال Firebase لهذا التطبيق بعد.", .english: "Firebase is not configured for this iOS app yet.", .french: "Firebase n’est pas encore configuré pour cette application iOS.", .italian: "Firebase non è ancora configurato per questa app iOS."],
            "registrationPending": [.arabic: "إنشاء الحسابات الجديدة متوقف مؤقتاً إلى أن نضيف سياسة الخصوصية وشروط الاستخدام المعتمدة من الرعية. يمكنك تسجيل الدخول بحسابك الحالي.", .english: "New account creation is paused until the parish-approved privacy policy and terms are added. You can still sign in with an existing account.", .french: "La création de nouveaux comptes est suspendue jusqu’à l’ajout de la politique de confidentialité et des conditions approuvées par la paroisse. Vous pouvez vous connecter avec un compte existant.", .italian: "La creazione di nuovi account è sospesa finché non saranno aggiunte l’informativa sulla privacy e le condizioni approvate dalla parrocchia. Puoi accedere con un account esistente."],
            "account": [.arabic: "الحساب", .english: "Account", .french: "Compte", .italian: "Account"],
            "name": [.arabic: "الاسم", .english: "Name", .french: "Nom", .italian: "Nome"],
            "email": [.arabic: "البريد الإلكتروني", .english: "Email address", .french: "Adresse e-mail", .italian: "Indirizzo email"],
            "password": [.arabic: "كلمة المرور", .english: "Password", .french: "Mot de passe", .italian: "Password"],
            "create": [.arabic: "إنشاء حساب", .english: "Create account", .french: "Créer un compte", .italian: "Crea account"],
            "login": [.arabic: "تسجيل الدخول", .english: "Sign in", .french: "Se connecter", .italian: "Accedi"],
            "haveAccount": [.arabic: "لديك حساب؟ تسجيل الدخول", .english: "Already have an account? Sign in", .french: "Vous avez déjà un compte ? Connectez-vous", .italian: "Hai già un account? Accedi"],
            "needAccount": [.arabic: "إنشاء حساب جديد", .english: "Create a new account", .french: "Créer un nouveau compte", .italian: "Crea un nuovo account"],
            "enableNotifications": [.arabic: "تفعيل الإشعارات", .english: "Enable notifications", .french: "Activer les notifications", .italian: "Attiva le notifiche"],
            "signOut": [.arabic: "تسجيل الخروج", .english: "Sign out", .french: "Se déconnecter", .italian: "Esci"],
            "signedOut": [.arabic: "تم تسجيل الخروج.", .english: "You have signed out.", .french: "Vous êtes déconnecté.", .italian: "Hai effettuato la disconnessione."],
            "verificationSent": [.arabic: "تم إنشاء الحساب. تحقق من بريدك الإلكتروني لتأكيده قبل استخدام الميزات التي تتطلب التحقق.", .english: "Account created. Check your email and verify it before using features that require verification.", .french: "Compte créé. Vérifiez votre adresse e-mail avant d’utiliser les fonctions qui exigent une vérification.", .italian: "Account creato. Verifica il tuo indirizzo email prima di usare le funzioni che richiedono la verifica."],
            "verifyFirst": [.arabic: "يرجى تأكيد بريدك الإلكتروني أولاً.", .english: "Please verify your email address first.", .french: "Veuillez d’abord vérifier votre adresse e-mail.", .italian: "Verifica prima il tuo indirizzo email."],
            "profile": [.arabic: "الملف الشخصي", .english: "Profile", .french: "Profil", .italian: "Profilo"],
            "close": [.arabic: "إغلاق", .english: "Close", .french: "Fermer", .italian: "Chiudi"]
        ]
        return strings[key]?[language] ?? strings[key]?[.english] ?? key
    }
}
