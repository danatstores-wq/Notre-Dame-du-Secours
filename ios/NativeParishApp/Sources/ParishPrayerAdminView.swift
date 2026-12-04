import SwiftUI

struct ParishPrayerAdminView: View {
    let language: ParishLanguage
    @EnvironmentObject private var backend: ParishBackend
    @State private var requests: [ParishPrayerAdminRecord] = []
    @State private var replies: [String: String] = [:]
    @State private var isLoading = false
    @State private var busyID: String?
    @State private var statusMessage = ""
    @State private var deleteTarget: ParishPrayerAdminRecord?
    @State private var showDeleteConfirmation = false

    private var labels: [String: String] {
        switch language {
        case .arabic:
            return ["title":"إدارة طلبات الصلاة","refresh":"تحديث","loading":"جارٍ التحميل…","empty":"لا توجد طلبات صلاة.","reply":"رد الكاهن","send":"حفظ الرد","block":"حظر الحساب","unblock":"إلغاء الحظر","delete":"حذف الطلب","confirm":"هل تريد حذف طلب الصلاة نهائياً؟","cancel":"إلغاء","done":"تم تنفيذ العملية.","savedNotificationFailed":"تم حفظ الرد، لكن تعذّر إرسال طلب الإشعار.","status":"الحالة","new":"جديد","replied":"تم الرد"]
        case .french:
            return ["title":"Gestion des intentions","refresh":"Actualiser","loading":"Chargement…","empty":"Aucune intention de prière.","reply":"Réponse du curé","send":"Enregistrer la réponse","block":"Bloquer le compte","unblock":"Débloquer le compte","delete":"Supprimer la demande","confirm":"Supprimer définitivement cette intention ?","cancel":"Annuler","done":"Opération terminée.","savedNotificationFailed":"Réponse enregistrée, mais la demande de notification n’a pas pu être envoyée.","status":"Statut","new":"Nouvelle","replied":"Répondue"]
        case .italian:
            return ["title":"Gestione delle intenzioni","refresh":"Aggiorna","loading":"Caricamento…","empty":"Nessuna intenzione di preghiera.","reply":"Risposta del parroco","send":"Salva la risposta","block":"Blocca account","unblock":"Sblocca account","delete":"Elimina richiesta","confirm":"Eliminare definitivamente questa richiesta?","cancel":"Annulla","done":"Operazione completata.","savedNotificationFailed":"Risposta salvata, ma non è stato possibile inviare la richiesta di notifica.","status":"Stato","new":"Nuova","replied":"Risposta inviata"]
        case .english:
            return ["title":"Prayer Request Administration","refresh":"Refresh","loading":"Loading…","empty":"There are no prayer requests.","reply":"Priest's reply","send":"Save reply","block":"Block account","unblock":"Unblock account","delete":"Delete request","confirm":"Permanently delete this prayer request?","cancel":"Cancel","done":"Action completed.","savedNotificationFailed":"Reply saved, but the notification request could not be sent.","status":"Status","new":"New","replied":"Replied"]
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(labels["title"] ?? "")
                    .font(.headline)
                    .foregroundStyle(ParishPalette.gold)
                Spacer()
                Button(labels["refresh"] ?? "") { Task { await refresh() } }
                    .disabled(isLoading)
            }

            if !statusMessage.isEmpty {
                Text(statusMessage)
                    .font(.footnote)
                    .foregroundStyle(ParishPalette.muted)
            }

            if isLoading && requests.isEmpty {
                ProgressView(labels["loading"] ?? "").tint(ParishPalette.gold)
                    .frame(maxWidth: .infinity)
            } else if requests.isEmpty {
                Text(labels["empty"] ?? "")
                    .foregroundStyle(ParishPalette.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ForEach(requests) { request in
                    requestCard(request)
                }
            }
        }
        .task { await refresh() }
        .confirmationDialog(labels["confirm"] ?? "", isPresented: $showDeleteConfirmation, titleVisibility: .visible) {
            Button(labels["delete"] ?? "", role: .destructive) {
                if let deleteTarget { Task { await delete(deleteTarget) } }
            }
            Button(labels["cancel"] ?? "", role: .cancel) {}
        }
    }

    private func requestCard(_ request: ParishPrayerAdminRecord) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(request.name.isEmpty ? request.email : request.name)
                .font(.headline)
                .foregroundStyle(.white)
            if !request.email.isEmpty {
                Text(request.email)
                    .font(.caption)
                    .foregroundStyle(ParishPalette.muted)
            }
            if let date = request.createdAt {
                Text(date.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption2)
                    .foregroundStyle(ParishPalette.muted)
            }
            Text(request.message)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled)

            Text(labels["status"]! + ": " + (request.reply.isEmpty ? labels["new"]! : labels["replied"]!))
                .font(.caption.weight(.semibold))
                .foregroundStyle(ParishPalette.gold)

            Text(labels["reply"] ?? "")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(ParishPalette.gold)
            TextEditor(text: Binding(
                get: { replies[request.id] ?? request.reply },
                set: { replies[request.id] = $0 }
            ))
            .scrollContentBackground(.hidden)
            .frame(minHeight: 90)
            .padding(6)
            .background(ParishPalette.background, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(ParishPalette.gold.opacity(0.3), lineWidth: 1))

            Button {
                Task { await saveReply(request) }
            } label: {
                actionLabel(labels["send"] ?? "", busy: busyID == request.id)
            }
            .disabled(busyID != nil || (replies[request.id] ?? request.reply).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

            if !request.userId.isEmpty {
                HStack {
                    Button {
                        Task { await setBlocked(request.userId, blocked: true) }
                    } label: {
                        Label(labels["block"] ?? "", systemImage: "hand.raised.fill")
                    }
                    .disabled(busyID != nil)
                    Button {
                        Task { await setBlocked(request.userId, blocked: false) }
                    } label: {
                        Label(labels["unblock"] ?? "", systemImage: "hand.thumbsup.fill")
                    }
                    .disabled(busyID != nil)
                }
                .font(.caption)
                .buttonStyle(.bordered)
            }

            Button(role: .destructive) {
                deleteTarget = request
                showDeleteConfirmation = true
            } label: {
                Label(labels["delete"] ?? "", systemImage: "trash")
                    .font(.caption)
            }
            .disabled(busyID != nil)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ParishPalette.card, in: RoundedRectangle(cornerRadius: 14))
    }

    private func actionLabel(_ title: String, busy: Bool) -> some View {
        HStack {
            if busy { ProgressView().tint(ParishPalette.background) }
            Text(title)
        }
        .font(.subheadline.bold())
        .foregroundStyle(ParishPalette.background)
        .frame(maxWidth: .infinity)
        .padding(11)
        .background(ParishPalette.gold, in: RoundedRectangle(cornerRadius: 10))
    }

    @MainActor
    private func refresh() async {
        guard backend.isPriest else {
            statusMessage = "Only the verified parish priest can manage prayer requests."
            return
        }
        isLoading = true
        defer { isLoading = false }
        do {
            requests = try await backend.loadAllPrayerRequests()
            for request in requests where replies[request.id] == nil {
                replies[request.id] = request.reply
            }
            statusMessage = ""
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    @MainActor
    private func saveReply(_ request: ParishPrayerAdminRecord) async {
        busyID = request.id
        defer { busyID = nil }
        do {
            try await backend.replyToPrayerRequest(id: request.id, reply: replies[request.id] ?? "")
            let notificationRequested = await backend.notifyPrayerReply(id: request.id)
            statusMessage = notificationRequested
                ? (labels["done"] ?? "")
                : (labels["savedNotificationFailed"] ?? "Reply saved, but notification could not be requested.")
            await refresh()
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    @MainActor
    private func setBlocked(_ userId: String, blocked: Bool) async {
        busyID = userId
        defer { busyID = nil }
        do {
            try await backend.setPrayerRequestBlocked(userId: userId, blocked: blocked)
            statusMessage = labels["done"] ?? ""
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    @MainActor
    private func delete(_ request: ParishPrayerAdminRecord) async {
        busyID = request.id
        defer { busyID = nil }
        do {
            try await backend.deletePrayerRequest(id: request.id)
            requests.removeAll { $0.id == request.id }
            replies[request.id] = nil
            statusMessage = labels["done"] ?? ""
        } catch {
            statusMessage = error.localizedDescription
        }
    }
}
