var __defProp = Object.defineProperty;
var __name = (target, value) => __defProp(target, "name", { value, configurable: true });

// cloudflare-worker.js
var NotificationBadgeCounter = class {
  constructor(state) {
    this.state = state;
  }
  async fetch(request) {
    if (request.method !== "POST")
      return new Response("Method not allowed", { status: 405 });
    let body;
    try {
      body = await request.json();
    } catch {
      return Response.json({ error: "Invalid JSON" }, { status: 400 });
    }
    return this.state.storage.transaction(async (txn) => {
      if (body.action === "rateLimit") {
        const bucket = String(body.bucket || "");
        const limit = Number(body.limit);
        const windowMs = Number(body.windowMs);
        if (!/^[a-z0-9-]{1,40}$/.test(bucket) || !Number.isInteger(limit) || limit < 1 || limit > 1e3 || !Number.isInteger(windowMs) || windowMs < 1e3 || windowMs > 36e5) {
          return Response.json({ error: "Invalid rate-limit configuration" }, { status: 400 });
        }
        const now = Date.now();
        const key = "rate:" + bucket;
        const current = await txn.get(key);
        if (!current || current.resetAt <= now) {
          await txn.put(key, { count: 1, resetAt: now + windowMs });
          return Response.json({ allowed: true, remaining: limit - 1 });
        }
        if (current.count >= limit) {
          return Response.json({ allowed: false, retryAfterMs: Math.max(1e3, current.resetAt - now) });
        }
        current.count += 1;
        await txn.put(key, current);
        return Response.json({ allowed: true, remaining: limit - current.count });
      }
      if (body.action === "claimPublication") {
        const category = String(body.category || "");
        const version = String(body.version || "");
        if (!["announcements", "parishLife", "massSchedule"].includes(category) || !version || version.length > 256)
          return Response.json({ error: "Invalid publication identity" }, { status: 400 });
        const key = "publication:" + category;
        const record = await txn.get(key) || { versions: [] };
        if (record.versions.some((item) => item.version === version))
          return Response.json({ claimed: false, duplicate: true });
        record.versions.push({ version, claimedAt: Date.now() });
        record.versions = record.versions.slice(-50);
        await txn.put(key, record);
        return Response.json({ claimed: true, duplicate: false });
      }
      const count = Number(await txn.get("unreadCount") || 0);
      if (body.action === "get")
        return Response.json({ count });
      const ids = Array.isArray(body.ids) ? [...new Set(body.ids.filter((id) => typeof id === "string" && /^[A-Za-z0-9_-]{8,150}$/.test(id)))].slice(0, 450) : [];
      let next = count, changed = 0;
      if (body.action === "increment") {
        for (const id of ids) {
          const key = "unread:" + id;
          if (!await txn.get(key)) {
            await txn.put(key, true);
            next++;
            changed++;
          }
        }
      } else if (body.action === "read") {
        for (const id of ids) {
          const key = "unread:" + id;
          if (await txn.get(key)) {
            await txn.delete(key);
            next = Math.max(0, next - 1);
            changed++;
          }
        }
      } else
        return Response.json({ error: "Invalid badge action" }, { status: 400 });
      await txn.put("unreadCount", next);
      return Response.json({ count: next, changed });
    });
  }
};
__name(NotificationBadgeCounter, "NotificationBadgeCounter");
async function badgeCounterRequest(env, uid, action, ids = []) {
  const id = env.NOTIFICATION_BADGES.idFromName(uid);
  const stub = env.NOTIFICATION_BADGES.get(id);
  const response = await stub.fetch("https://notification-badge.internal/", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ action, ids })
  });
  if (!response.ok)
    throw new Error("Notification badge counter failed (" + response.status + ").");
  return response.json();
}
__name(badgeCounterRequest, "badgeCounterRequest");
async function claimContentPublication(env, category, version) {
  const id = env.NOTIFICATION_BADGES.idFromName("content-publication-deduplication");
  const stub = env.NOTIFICATION_BADGES.get(id);
  const response = await stub.fetch("https://notification-badge.internal/", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ action: "claimPublication", category, version })
  });
  if (!response.ok)
    throw new Error("Content publication deduplication failed (" + response.status + ").");
  return response.json();
}
__name(claimContentPublication, "claimContentPublication");
async function enforceRateLimit(env, identity, bucket, limit, windowMs) {
  const id = env.NOTIFICATION_BADGES.idFromName(identity);
  const stub = env.NOTIFICATION_BADGES.get(id);
  const response = await stub.fetch("https://notification-badge.internal/", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ action: "rateLimit", bucket, limit, windowMs })
  });
  if (!response.ok)
    throw new Error("Rate-limit service failed (" + response.status + ").");
  return response.json();
}
__name(enforceRateLimit, "enforceRateLimit");
var APP_ORIGIN = "https://danatstores-wq.github.io";
var ALLOWED_ORIGINS = /* @__PURE__ */ new Set([APP_ORIGIN, "null", "http://localhost", "https://localhost", "http://127.0.0.1", "https://127.0.0.1", "https://appassets.androidplatform.net"]);
var ADMIN_EMAIL = "notredamedusecours5@gmail.com";
var FIREBASE_PROJECT = "notre-dame-du-secours";
var IMAGEKIT_API = "https://api.imagekit.io/v1";
function cors(origin) {
  const opaqueLocalOrigin =
    !origin || origin === "null" || origin === "file://";

  const allowed = opaqueLocalOrigin
    ? "*"
    : (ALLOWED_ORIGINS.has(origin) ? origin : "null");

  return {
    "Access-Control-Allow-Origin": allowed,
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Access-Control-Allow-Headers": "Authorization, Content-Type",
    "Access-Control-Max-Age": "86400",
    "Vary": "Origin"
  };
}
__name(cors, "cors");
function json(data, status, origin) {
  return new Response(JSON.stringify(data), {
    status: status || 200,
    headers: { "Content-Type": "application/json", "X-Content-Type-Options": "nosniff", "Cache-Control": "no-store", ...cors(origin) }
  });
}
__name(json, "json");
function basicAuth(env) {
  return "Basic " + btoa(env.IMAGEKIT_PRIVATE_KEY + ":");
}
__name(basicAuth, "basicAuth");
async function lookupFirebaseUser(request, env) {
  const auth = request.headers.get("Authorization") || "";
  if (!auth.startsWith("Bearer "))
    return null;
  const idToken = auth.slice(7);
  const response = await fetch("https://identitytoolkit.googleapis.com/v1/accounts:lookup?key=" + encodeURIComponent(env.FIREBASE_WEB_API_KEY), {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ idToken })
  });
  const responseText = await response.text();
  let data = {};
  try {
    data = responseText ? JSON.parse(responseText) : {};
  } catch {
  }
  if (!response.ok) {
    console.warn("Firebase token verification rejected a request (HTTP " + response.status + ").");
    return { error: "Sign-in verification failed. Please sign out and sign in again." };
  }
  const user = data.users && data.users[0];
  if (!user)
    return { error: "Firebase did not return an account for this login. Please sign out and sign in again." };
  if (user.disabled === true)
    return { error: "The Firebase account is disabled." };
  if (user.emailVerified !== true)
    return { error: "Firebase reports that this account email is not verified. Sign out and sign in again after verifying it." };
  return { user, idToken };
}
__name(lookupFirebaseUser, "lookupFirebaseUser");
async function verifyPriest(request, env) {
  const result = await lookupFirebaseUser(request, env);
  if (result && result.error)
    return { ok: false, error: result.error };
  if (!result || String(result.user.email || "").toLowerCase() !== ADMIN_EMAIL)
    return { ok: false, error: "The signed-in Firebase account is not the configured parish priest account." };
  return { ok: true, uid: result.user.localId };
}
__name(verifyPriest, "verifyPriest");
function firestoreFieldsToPlain(fields) {
  return Object.fromEntries(Object.entries(fields || {}).map(([key, value]) => [key, firestoreToPlain(value)]));
}
__name(firestoreFieldsToPlain, "firestoreFieldsToPlain");
function normalizeNotificationPreferences(value) {
  const source = value && typeof value === "object" ? value : {};
  return {
    announcements: typeof source.announcements === "boolean" ? source.announcements : true,
    massSchedule: typeof source.massSchedule === "boolean" ? source.massSchedule : true,
    parishLife: typeof source.parishLife === "boolean" ? source.parishLife : false,
    prayerReplies: typeof source.prayerReplies === "boolean" ? source.prayerReplies : true
  };
}
__name(normalizeNotificationPreferences, "normalizeNotificationPreferences");
function notificationPreferenceEnabled(userPreferences, devicePreferences, category) {
  if (userPreferences && typeof userPreferences[category] === "boolean")
    return userPreferences[category];
  if (devicePreferences && typeof devicePreferences[category] === "boolean")
    return devicePreferences[category];
  return category !== "parishLife";
}
__name(notificationPreferenceEnabled, "notificationPreferenceEnabled");
function notificationRecipientPreferenceEnabled(userPreferences, devices, category) {
  if (userPreferences && typeof userPreferences[category] === "boolean")
    return userPreferences[category];
  const registeredDevices = Array.isArray(devices) ? devices : [];
  if (registeredDevices.length)
    return registeredDevices.some((device) => notificationPreferenceEnabled({}, device.preferences, category));
  return category !== "parishLife";
}
__name(notificationRecipientPreferenceEnabled, "notificationRecipientPreferenceEnabled");
async function listParishionerAccounts(idToken, env) {
  const base = "https://firestore.googleapis.com/v1/projects/" + FIREBASE_PROJECT + "/databases/(default)/documents/users";
  const users = [];
  let pageToken = "";
  let pages = 0;
  do {
    const url = new URL(base);
    url.searchParams.set("pageSize", "1000");
    url.searchParams.set("key", env.FIREBASE_WEB_API_KEY);
    if (pageToken)
      url.searchParams.set("pageToken", pageToken);
    const response = await fetch(url, { headers: { "Authorization": "Bearer " + idToken } });
    if (!response.ok) {
      console.warn("Firestore parishioner account lookup failed (HTTP " + response.status + ").");
      return { error: "Could not load parishioner accounts. Please try again." };
    }
    const page = await response.json();
    for (const document of page.documents || []) {
      const uid = (document.name || "").split("/documents/users/")[1] || "";
      if (!uid || uid.includes("/"))
        continue;
      const fields = firestoreFieldsToPlain(document.fields);
      users.push({
        uid,
        language: ["ar", "en", "fr", "it"].includes(fields.language) ? fields.language : "en",
        notificationPreferences: fields.notificationPreferences && typeof fields.notificationPreferences === "object" ? fields.notificationPreferences : {}
      });
    }
    pageToken = page.nextPageToken || "";
    pages++;
  } while (pageToken && pages < 100);
  if (pageToken)
    return { error: "The parish account list exceeded the safe pagination limit." };
  return { users };
}
__name(listParishionerAccounts, "listParishionerAccounts");
async function createNotificationInboxEntries(idToken, userIds, category, section, translations, data, env) {
  const uniqueUsers = [...new Set((userIds || []).filter(Boolean))];
  let created = 0, failed = 0;
  const badgeCounts = {};
  const base = "https://firestore.googleapis.com/v1/projects/" + FIREBASE_PROJECT + "/databases/(default)/documents/";
  for (const uid of uniqueUsers) {
    const recipientCopy = translations[uid] || translations.default || {};
    const language = recipientCopy.language || "en";
    const copy = recipientCopy.copy || translations[language] || translations.default || { title: "Parish notification", body: "A new parish notification is available." };
    const notificationId = crypto.randomUUID();
    const url = new URL(base + "users/" + encodeURIComponent(uid) + "/notificationInbox/" + notificationId);
    url.searchParams.set("key", env.FIREBASE_WEB_API_KEY);
    const fields = {
      category: { stringValue: category },
      section: { stringValue: section },
      title: { stringValue: copy.title },
      body: { stringValue: copy.body },
      createdAt: { timestampValue: (/* @__PURE__ */ new Date()).toISOString() },
      read: { booleanValue: false },
      data: { mapValue: { fields: Object.fromEntries(Object.entries(data || {}).filter(([key, value]) => typeof value === "string").map(([key, value]) => [key, { stringValue: value }])) } }
    };
    try {
      const response = await fetch(url, { method: "PATCH", headers: { "Authorization": "Bearer " + idToken, "Content-Type": "application/json" }, body: JSON.stringify({ fields }) });
      if (response.ok) {
        created++;
        try {
          const badge = await badgeCounterRequest(env, uid, "increment", [notificationId]);
          badgeCounts[uid] = badge.count;
        } catch {
          console.warn("Notification badge increment failed.");
        }
      } else {
        failed++;
        console.warn("Notification inbox write failed (HTTP " + response.status + ").");
      }
    } catch {
      failed++;
      console.warn("Notification inbox write encountered a network error.");
    }
  }
  return { inboxCreated: created, inboxFailed: failed, badgeCounts };
}
__name(createNotificationInboxEntries, "createNotificationInboxEntries");
function base64UrlBytes(bytes) {
  let binary = "";
  for (const byte of bytes)
    binary += String.fromCharCode(byte);
  return btoa(binary).replace(/=/g, "").replace(/\+/g, "-").replace(/\//g, "_");
}
__name(base64UrlBytes, "base64UrlBytes");
function base64UrlText(value) {
  return base64UrlBytes(new TextEncoder().encode(value));
}
__name(base64UrlText, "base64UrlText");
async function getFcmAccessToken(env) {
  if (!env.FCM_SERVICE_ACCOUNT_JSON)
    throw new Error("FCM_SERVICE_ACCOUNT_JSON is not configured in Cloudflare.");
  const service = JSON.parse(env.FCM_SERVICE_ACCOUNT_JSON);
  const now = Math.floor(Date.now() / 1e3);
  const header = base64UrlText(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const claims = base64UrlText(JSON.stringify({
    iss: service.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600
  }));
  const unsigned = header + "." + claims;
  const pem = service.private_key.replace(/-----BEGIN PRIVATE KEY-----|-----END PRIVATE KEY-----|\s/g, "");
  const binary = atob(pem);
  const keyBytes = Uint8Array.from(binary, (ch) => ch.charCodeAt(0));
  const key = await crypto.subtle.importKey("pkcs8", keyBytes, { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"]);
  const signature = await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(unsigned));
  const assertion = unsigned + "." + base64UrlBytes(new Uint8Array(signature));
  const response = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion })
  });
  const data = await response.json();
  if (!response.ok || !data.access_token)
    throw new Error("Could not obtain an FCM access token: " + (data.error_description || data.error || response.status));
  return data.access_token;
}
__name(getFcmAccessToken, "getFcmAccessToken");
async function registerDevice(request, env, origin) {
  const auth = await lookupFirebaseUser(request, env);
  if (auth && auth.error)
    return json({ error: auth.error }, 401, origin);
  if (!auth)
    return json({ error: "Please sign in with a verified account." }, 401, origin);
  const registrationLimit = await enforceRateLimit(env, "user:" + auth.user.localId, "device-registration", 20, 6e4);
  if (!registrationLimit.allowed)
    return json({ error: "Too many device registration requests. Please wait and try again." }, 429, origin);
  let body;
  try {
    body = await request.json();
  } catch {
    return json({ error: "Invalid JSON body." }, 400, origin);
  }
  const uid = String(body.uid || "");
  const token = String(body.token || "").trim();
  const platform = String(body.platform || "");
  const language = ["ar", "en", "fr", "it"].includes(body.language) ? body.language : "en";
  const supplied = body.preferences && typeof body.preferences === "object" ? body.preferences : {};
  if (uid !== auth.user.localId || !token || token.length > 4096 || !["android", "ios"].includes(platform)) {
    return json({ error: "Invalid device registration." }, 400, origin);
  }
  const userUrl = new URL("https://firestore.googleapis.com/v1/projects/" + FIREBASE_PROJECT + "/databases/(default)/documents/users/" + encodeURIComponent(uid));
  userUrl.searchParams.set("key", env.FIREBASE_WEB_API_KEY);
  const userResponse = await fetch(userUrl, { headers: { "Authorization": "Bearer " + auth.idToken } });
  if (!userResponse.ok && userResponse.status !== 404) {
    console.warn("Firebase account preference lookup failed (HTTP " + userResponse.status + ").");
    return json({ error: "Could not verify notification preferences. Please try again." }, 502, origin);
  }
  const userFields = userResponse.ok ? firestoreFieldsToPlain((await userResponse.json()).fields) : {};
  const savedPreferences = userFields.notificationPreferences && typeof userFields.notificationPreferences === "object" ? userFields.notificationPreferences : {};
  const preferences = normalizeNotificationPreferences({
    announcements: typeof savedPreferences.announcements === "boolean" ? savedPreferences.announcements : supplied.announcements,
    massSchedule: typeof savedPreferences.massSchedule === "boolean" ? savedPreferences.massSchedule : supplied.massSchedule,
    parishLife: typeof savedPreferences.parishLife === "boolean" ? savedPreferences.parishLife : supplied.parishLife,
    prayerReplies: typeof savedPreferences.prayerReplies === "boolean" ? savedPreferences.prayerReplies : supplied.prayerReplies
  });
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(platform + ":" + token));
  const deviceId = platform + "_" + Array.from(new Uint8Array(digest)).map((b) => b.toString(16).padStart(2, "0")).join("");
  const url = new URL("https://firestore.googleapis.com/v1/projects/" + FIREBASE_PROJECT + "/databases/(default)/documents/users/" + encodeURIComponent(uid) + "/devices/" + deviceId);
  url.searchParams.set("key", env.FIREBASE_WEB_API_KEY);
  const response = await fetch(url, {
    method: "PATCH",
    headers: { "Authorization": "Bearer " + auth.idToken, "Content-Type": "application/json" },
    body: JSON.stringify({ fields: {
      token: { stringValue: token },
      platform: { stringValue: platform },
      language: { stringValue: language },
      preferences: { mapValue: { fields: Object.fromEntries(Object.entries(preferences).map(([key, value]) => [key, { booleanValue: value }])) } },
      updatedAt: { timestampValue: (/* @__PURE__ */ new Date()).toISOString() }
    } })
  });
  if (!response.ok) {
    console.warn("Firebase device-token write failed (HTTP " + response.status + ").");
    return json({ error: "Could not save this device token. Please try again." }, 502, origin);
  }
  return json({ registered: true, platform, preferences }, 200, origin);
}
__name(registerDevice, "registerDevice");
async function getApnsProviderToken(env) {
  if (!env.APNS_TEAM_ID || !env.APNS_KEY_ID || !env.APNS_PRIVATE_KEY) {
    throw new Error("APNs credentials are not configured in Cloudflare.");
  }
  const now = Math.floor(Date.now() / 1e3);
  const header = base64UrlText(JSON.stringify({ alg: "ES256", kid: env.APNS_KEY_ID }));
  const claims = base64UrlText(JSON.stringify({ iss: env.APNS_TEAM_ID, iat: now }));
  const unsigned = header + "." + claims;
  const pem = env.APNS_PRIVATE_KEY.replace(/-----BEGIN PRIVATE KEY-----|-----END PRIVATE KEY-----|\s/g, "");
  const binary = atob(pem);
  const keyBytes = Uint8Array.from(binary, (ch) => ch.charCodeAt(0));
  const key = await crypto.subtle.importKey("pkcs8", keyBytes, { name: "ECDSA", namedCurve: "P-256" }, false, ["sign"]);
  const signature = await crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, key, new TextEncoder().encode(unsigned));
  return unsigned + "." + base64UrlBytes(new Uint8Array(signature));
}
__name(getApnsProviderToken, "getApnsProviderToken");
async function sendApnsNotification(deviceToken, notification, data, env, providerToken, badgeCount) {
  if (!env.APNS_BUNDLE_ID)
    throw new Error("APNS_BUNDLE_ID is not configured in Cloudflare.");
  const response = await fetch("https://api.push.apple.com/3/device/" + encodeURIComponent(deviceToken), {
    method: "POST",
    headers: {
      "authorization": "bearer " + providerToken,
      "apns-topic": env.APNS_BUNDLE_ID,
      "apns-push-type": "alert",
      "apns-priority": "10",
      "content-type": "application/json"
    },
    body: JSON.stringify({
      aps: { alert: { title: notification.title, body: notification.body }, sound: "default", ...Number.isInteger(badgeCount) ? { badge: badgeCount } : {} },
      ...data
    })
  });
  if (!response.ok)
    throw new Error("APNs rejected a notification (" + response.status + "): " + (await response.text()).slice(0, 200));
}
__name(sendApnsNotification, "sendApnsNotification");
async function deliverPushNotifications(devices, notificationForDevice, data, env, badgeCounts = {}) {
  let sent = 0, failed = 0, pendingApple = 0, fcmToken = null, apnsToken = null, deliveryError = "";
  for (const device of devices) {
    if (!device.token)
      continue;
    const notification = notificationForDevice(device);
    if (device.platform === "android") {
      try {
        if (!fcmToken)
          fcmToken = await getFcmAccessToken(env);
        const response = await fetch("https://fcm.googleapis.com/v1/projects/" + FIREBASE_PROJECT + "/messages:send", {
          method: "POST",
          headers: { "Authorization": "Bearer " + fcmToken, "Content-Type": "application/json" },
          body: JSON.stringify({ message: {
            token: device.token,
            notification,
            data: Object.fromEntries(Object.entries(data).map(([key, value]) => [key, String(value)])),
            android: { priority: "high", notification: { channel_id: data.type === "prayer_reply" ? "prayer-replies-sound-v2" : "parish-updates-sound-v2", sound: "default", ...Number.isInteger(badgeCounts[device.userId]) ? { notification_count: badgeCounts[device.userId] } : {} } }
          } })
        });
        if (response.ok)
          sent++;
        else {
          failed++;
          deliveryError = "FCM HTTP " + response.status + ". Please check server logs.";
        }
      } catch {
        failed++;
        deliveryError = "FCM delivery failed. Please check server logs.";
      }
    } else if (device.platform === "ios") {
      if (!(env.APNS_TEAM_ID && env.APNS_KEY_ID && env.APNS_PRIVATE_KEY && env.APNS_BUNDLE_ID)) {
        pendingApple++;
        continue;
      }
      try {
        if (!apnsToken)
          apnsToken = await getApnsProviderToken(env);
        await sendApnsNotification(device.token, notification, data, env, apnsToken, badgeCounts[device.userId]);
        sent++;
      } catch {
        failed++;
        deliveryError = "Apple push delivery failed. Please check server logs.";
      }
    }
  }
  return { sent, failed, pendingApple, ...deliveryError ? { deliveryError } : {} };
}
__name(deliverPushNotifications, "deliverPushNotifications");
async function notifyPrayerReply(request, env, origin) {
  const auth = await lookupFirebaseUser(request, env);
  if (auth && auth.error)
    return json({ error: auth.error }, 401, origin);
  if (!auth || String(auth.user.email || "").toLowerCase() !== ADMIN_EMAIL)
    return json({ error: "Only the verified parish priest can send reply notifications." }, 403, origin);
  const adminLimit = await enforceRateLimit(env, "user:" + auth.user.localId, "admin-actions", 20, 6e4);
  if (!adminLimit.allowed)
    return json({ error: "Too many administrative requests. Please wait and try again." }, 429, origin);
  let body;
  try {
    body = await request.json();
  } catch {
    return json({ error: "Invalid JSON body." }, 400, origin);
  }
  const requestId = String(body.requestId || "");
  if (!/^[A-Za-z0-9_-]{10,150}$/.test(requestId))
    return json({ error: "Invalid prayer request ID." }, 400, origin);
  const base = "https://firestore.googleapis.com/v1/projects/" + FIREBASE_PROJECT + "/databases/(default)/documents/";
  const prayerUrl = new URL(base + "prayerRequests/" + encodeURIComponent(requestId));
  prayerUrl.searchParams.set("key", env.FIREBASE_WEB_API_KEY);
  const prayerResponse = await fetch(prayerUrl, { headers: { "Authorization": "Bearer " + auth.idToken } });
  if (!prayerResponse.ok)
    return json({ error: "Could not load the prayer request." }, 404, origin);
  const requestData = firestoreFieldsToPlain((await prayerResponse.json()).fields);
  if (!requestData.userId || !requestData.reply)
    return json({ error: "The prayer request has no saved reply." }, 400, origin);
  const devicesUrl = new URL(base + "users/" + encodeURIComponent(requestData.userId) + "/devices");
  devicesUrl.searchParams.set("key", env.FIREBASE_WEB_API_KEY);
  devicesUrl.searchParams.set("pageSize", "100");
  const devicesResponse = await fetch(devicesUrl, { headers: { "Authorization": "Bearer " + auth.idToken } });
  if (!devicesResponse.ok)
    return json({ error: "Could not load the requester's registered devices." }, 502, origin);
  const deviceDocs = (await devicesResponse.json()).documents || [];
  const devices = deviceDocs.map((doc) => {
    const device = firestoreFieldsToPlain(doc.fields);
    const path = doc.name.split("/documents/users/")[1] || "";
    device.userId = path.split("/")[0];
    return device;
  });
  const userUrl = new URL(base + "users/" + encodeURIComponent(requestData.userId));
  userUrl.searchParams.set("key", env.FIREBASE_WEB_API_KEY);
  const userResponse = await fetch(userUrl, { headers: { "Authorization": "Bearer " + auth.idToken } });
  if (!userResponse.ok && userResponse.status !== 404)
    return json({ error: "Could not verify the requester's notification preferences." }, 502, origin);
  const userFields = userResponse.ok ? firestoreFieldsToPlain((await userResponse.json()).fields) : {};
  const userPreferences = userFields.notificationPreferences && typeof userFields.notificationPreferences === "object" ? userFields.notificationPreferences : {};
  const prayerRepliesEnabled = notificationRecipientPreferenceEnabled(userPreferences, devices, "prayerReplies");
  const eligibleDevices = devices.filter((device) => device.token && notificationPreferenceEnabled(userPreferences, device.preferences, "prayerReplies"));
  const translations = {
    ar: { title: "\u0643\u0646\u064A\u0633\u0629 \u0633\u064A\u062F\u0629 \u0627\u0644\u0645\u0639\u0648\u0646\u0627\u062A", body: "\u0623\u0631\u0633\u0644 \u0643\u0627\u0647\u0646 \u0627\u0644\u0631\u0639\u064A\u0629 \u0631\u062F\u0627\u064B \u0639\u0644\u0649 \u0637\u0644\u0628 \u0627\u0644\u0635\u0644\u0627\u0629." },
    en: { title: "Notre-Dame-du-Secours", body: "The parish priest has replied to your prayer request." },
    fr: { title: "Notre-Dame-du-Secours", body: "Le cur\xE9 a r\xE9pondu \xE0 votre intention de pri\xE8re." },
    it: { title: "Notre-Dame-du-Secours", body: "Il parroco ha risposto alla tua intenzione di preghiera." }
  };
  const recipientLanguage = devices.find((device) => device.userId === requestData.userId)?.language || "en";
  const inboxCopy = { [requestData.userId]: { language: recipientLanguage, copy: translations[recipientLanguage] || translations.en } };
  const notificationData = { type: "prayer_reply", section: "prayerRequests", requestId };
  const eligibleUserIds = prayerRepliesEnabled ? [requestData.userId] : [];
  const inbox = await createNotificationInboxEntries(auth.idToken, eligibleUserIds, "prayerReplies", "prayerRequests", inboxCopy, notificationData, env);
  const delivery = await deliverPushNotifications(eligibleDevices, (device) => translations[device.language] || translations.en, notificationData, env, inbox.badgeCounts);
  return json({ ...delivery, ...inbox, eligibleRecipients: eligibleUserIds.length }, 200, origin);
}
__name(notifyPrayerReply, "notifyPrayerReply");
async function notifyContentUpdate(request, env, origin) {
  const auth = await lookupFirebaseUser(request, env);
  if (auth && auth.error)
    return json({ error: auth.error }, 401, origin);
  if (!auth || String(auth.user.email || "").toLowerCase() !== ADMIN_EMAIL)
    return json({ error: "Only the verified parish priest can publish parish notifications." }, 403, origin);
  const adminLimit = await enforceRateLimit(env, "user:" + auth.user.localId, "admin-actions", 20, 6e4);
  if (!adminLimit.allowed)
    return json({ error: "Too many administrative requests. Please wait and try again." }, 429, origin);
  let body;
  try {
    body = await request.json();
  } catch {
    return json({ error: "Invalid JSON body." }, 400, origin);
  }
  const key = String(body.key || ""), categories = { announcements: "announcements", parishLife: "parishLife", massSchedule: "massSchedule" };
  if (!categories[key])
    return json({ error: "This content type does not send push notifications." }, 400, origin);
  const base = "https://firestore.googleapis.com/v1/projects/" + FIREBASE_PROJECT + "/databases/(default)/documents/";
  const contentUrl = new URL(base + "siteContent/" + key);
  contentUrl.searchParams.set("key", env.FIREBASE_WEB_API_KEY);
  const contentResponse = await fetch(contentUrl, { headers: { "Authorization": "Bearer " + auth.idToken } });
  if (!contentResponse.ok)
    return json({ error: "Could not verify the published parish content." }, 502, origin);
  const contentDocument = await contentResponse.json();
  const publicationVersion = String(contentDocument.updateTime || "");
  if (!publicationVersion)
    return json({ error: "Published content has no version timestamp; notification was not sent." }, 502, origin);
  const payload = firestoreFieldsToPlain(contentDocument.fields).payload || {};
  let entries = key === "announcements" ? payload.announcements || [] : key === "parishLife" ? ["groups", "activities", "galleries", "videos"].flatMap((section) => Array.isArray(payload[section]) ? payload[section] : []) : payload.massSchedule || [];
  if (!Array.isArray(entries) || !entries.length)
    return json({ sent: 0, failed: 0, pendingApple: 0, message: "No published items were found." }, 200, origin);
  entries = entries.slice().sort((a, b) => String(b.date || b.startDate || "").localeCompare(String(a.date || a.startDate || "")));
  const titles = {
    announcements: { ar: "\u0625\u0639\u0644\u0627\u0646 \u0631\u0639\u0648\u064A \u062C\u062F\u064A\u062F", en: "New Parish Announcement", fr: "Nouvelle annonce paroissiale", it: "Nuovo avviso parrocchiale" },
    parishLife: { ar: "\u062A\u062D\u062F\u064A\u062B \u062C\u062F\u064A\u062F \u0641\u064A \u062D\u064A\u0627\u0629 \u0627\u0644\u0631\u0639\u064A\u0629", en: "New parish life update", fr: "Nouvelle actualit\xE9 paroissiale", it: "Nuovo aggiornamento della vita parrocchiale" },
    massSchedule: { ar: "\u062A\u062D\u062F\u064A\u062B \u0645\u0648\u0627\u0639\u064A\u062F \u0627\u0644\u0642\u062F\u0627\u062F\u064A\u0633", en: "Mass schedule updated", fr: "Horaires des Messes mis \xE0 jour", it: "Orari delle Messe aggiornati" }
  };
  const bodies = {
    announcements: { ar: "\u0646\u0634\u0631 \u0643\u0627\u0647\u0646 \u0627\u0644\u0631\u0639\u064A\u0629 \u0625\u0639\u0644\u0627\u0646\u0627\u064B \u062C\u062F\u064A\u062F\u0627\u064B.", en: "The parish priest has published a new announcement.", fr: "Le cur\xE9 a publi\xE9 une nouvelle annonce.", it: "Il parroco ha pubblicato un nuovo avviso." },
    parishLife: { ar: "\u0623\u064F\u0636\u064A\u0641\u062A \u0645\u0639\u0644\u0648\u0645\u0627\u062A \u0623\u0648 \u0646\u0634\u0627\u0637\u0627\u062A \u0623\u0648 \u0635\u0648\u0631 \u0623\u0648 \u0641\u064A\u062F\u064A\u0648\u0647\u0627\u062A \u062C\u062F\u064A\u062F\u0629 \u0625\u0644\u0649 \u062D\u064A\u0627\u0629 \u0627\u0644\u0631\u0639\u064A\u0629.", en: "New parish information, activities, photos or videos are available.", fr: "De nouvelles informations, activit\xE9s, photos ou vid\xE9os sont disponibles.", it: "Sono disponibili nuove informazioni, attivit\xE0, foto o video." },
    massSchedule: { ar: "\u062A\u0645 \u062A\u062D\u062F\u064A\u062B \u0628\u0631\u0646\u0627\u0645\u062C \u0627\u0644\u0642\u062F\u0627\u062F\u064A\u0633 \u0648\u0627\u0644\u0623\u0646\u0634\u0637\u0629.", en: "The parish has updated its Mass schedule or activities.", fr: "La paroisse a mis \xE0 jour les horaires des Messes ou les activit\xE9s.", it: "La parrocchia ha aggiornato gli orari delle Messe o le attivit\xE0." }
  };
  const queryUrl = new URL(base + ":runQuery");
  queryUrl.searchParams.set("key", env.FIREBASE_WEB_API_KEY);
  const queryResponse = await fetch(queryUrl, {
    method: "POST",
    headers: { "Authorization": "Bearer " + auth.idToken, "Content-Type": "application/json" },
    body: JSON.stringify({ structuredQuery: { from: [{ collectionId: "devices", allDescendants: true }], limit: 1e3 } })
  });
  if (!queryResponse.ok) {
    console.warn("Firestore device lookup failed (HTTP " + queryResponse.status + ").");
    return json({ error: "Could not load parishioner devices. Please try again." }, 502, origin);
  }
  const rows = await queryResponse.json();
  const accountResult = await listParishionerAccounts(auth.idToken, env);
  if (accountResult.error)
    return json({ error: accountResult.error }, 502, origin);
  const accounts = accountResult.users || [];
  const accountByUid = new Map(accounts.map((account) => [account.uid, account]));
  const recipientDevices = rows.filter((row) => row.document).map((row) => {
    const device = firestoreFieldsToPlain(row.document.fields);
    const parts = row.document.name.split("/documents/users/")[1] || "";
    device.userId = parts.split("/")[0];
    return device;
  }).filter((device) => device.userId);
  const devices = recipientDevices.filter((device) => {
    const account = accountByUid.get(device.userId);
    const userPreferences = account?.notificationPreferences || {};
    return device.token && notificationPreferenceEnabled(userPreferences, device.preferences, categories[key]);
  });
  const latestAnnouncement = key === "announcements" ? entries[0] : null;
  const candidateVoiceUrl = latestAnnouncement?.voiceNote?.url;
  const voiceNoteUrl = typeof candidateVoiceUrl === "string" && /^https:\/\/(?:[A-Za-z0-9-]+\.)*imagekit\.io\//i.test(candidateVoiceUrl) ? candidateVoiceUrl : "";
  const voiceBodies = {
    ar: "\u0646\u0634\u0631 \u0643\u0627\u0647\u0646 \u0627\u0644\u0631\u0639\u064A\u0629 \u0625\u0639\u0644\u0627\u0646\u0627\u064B \u062C\u062F\u064A\u062F\u0627\u064B \u064A\u062A\u0636\u0645\u0646 \u062A\u0633\u062C\u064A\u0644\u0627\u064B \u0635\u0648\u062A\u064A\u0627\u064B. \u0627\u0636\u063A\u0637 \u0644\u0644\u0627\u0633\u062A\u0645\u0627\u0639.",
    en: "A new parish announcement includes a voice note. Tap to listen.",
    fr: "Une nouvelle annonce paroissiale contient un message vocal. Touchez pour \xE9couter.",
    it: "Un nuovo avviso parrocchiale include un messaggio vocale. Tocca per ascoltare."
  };
  const notificationData = { type: "parish_content", section: key };
  if (voiceNoteUrl)
    notificationData.voiceNoteUrl = voiceNoteUrl;
  const inboxTranslations = {};
  for (const account of accounts) {
    const language = account.language;
    inboxTranslations[account.uid] = { language, copy: { title: titles[key][language] || titles[key].en, body: voiceNoteUrl && key === "announcements" ? voiceBodies[language] || voiceBodies.en : bodies[key][language] || bodies[key].en } };
  }
  for (const device of recipientDevices) {
    const userId = device.userId;
    if (!userId || inboxTranslations[userId])
      continue;
    const language = ["ar", "en", "fr", "it"].includes(device.language) ? device.language : "en";
    inboxTranslations[userId] = { language, copy: { title: titles[key][language] || titles[key].en, body: voiceNoteUrl && key === "announcements" ? voiceBodies[language] || voiceBodies.en : bodies[key][language] || bodies[key].en } };
  }
  const allRecipientIds = [.../* @__PURE__ */ new Set([...accounts.map((account) => account.uid), ...recipientDevices.map((device) => device.userId)])];
  const eligibleRecipientIds = allRecipientIds.filter((uid) => {
    const account = accountByUid.get(uid);
    const accountDevices = recipientDevices.filter((device) => device.userId === uid);
    const userPreferences = account?.notificationPreferences || {};
    return notificationRecipientPreferenceEnabled(userPreferences, accountDevices, categories[key]);
  });
  const publicationClaim = await claimContentPublication(env, key, publicationVersion);
  if (publicationClaim.duplicate)
    return json({ sent: 0, failed: 0, pendingApple: 0, inboxCreated: 0, inboxFailed: 0, duplicate: true, message: "This saved publication has already generated its notifications." }, 200, origin);
  const inbox = await createNotificationInboxEntries(auth.idToken, eligibleRecipientIds, key, key, inboxTranslations, notificationData, env);
  const delivery = await deliverPushNotifications(devices, (device) => {
    const language = inboxTranslations[device.userId]?.language || (["ar", "en", "fr", "it"].includes(device.language) ? device.language : "en");
    return {
      title: titles[key][language] || titles[key].en,
      body: voiceNoteUrl && key === "announcements" ? voiceBodies[language] || voiceBodies.en : bodies[key][language] || bodies[key].en
    };
  }, notificationData, env, inbox.badgeCounts);
  return json({ ...delivery, ...inbox, registeredAccounts: accounts.length, registeredDevices: recipientDevices.length, eligibleDevices: devices.length }, 200, origin);
}
__name(notifyContentUpdate, "notifyContentUpdate");
async function uploadAuth(env) {
  const token = crypto.randomUUID();
  const expire = Math.floor(Date.now() / 1e3) + 60 * 2;
  const key = await crypto.subtle.importKey("raw", new TextEncoder().encode(env.IMAGEKIT_PRIVATE_KEY), { name: "HMAC", hash: "SHA-1" }, false, ["sign"]);
  const signatureBytes = await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(token + expire));
  const signature = Array.from(new Uint8Array(signatureBytes)).map((b) => b.toString(16).padStart(2, "0")).join("");
  return { token, expire, signature, publicKey: env.IMAGEKIT_PUBLIC_KEY };
}
__name(uploadAuth, "uploadAuth");
async function listSiteContent(env) {
  const docs = [];
  let pageToken = "";
  do {
    const url = new URL("https://firestore.googleapis.com/v1/projects/" + FIREBASE_PROJECT + "/databases/(default)/documents/siteContent");
    url.searchParams.set("pageSize", "100");
    url.searchParams.set("key", env.FIREBASE_WEB_API_KEY);
    if (pageToken)
      url.searchParams.set("pageToken", pageToken);
    const response = await fetch(url);
    if (!response.ok)
      throw new Error("Could not verify published media references in Firestore (" + response.status + ").");
    const data = await response.json();
    docs.push(...data.documents || []);
    pageToken = data.nextPageToken || "";
  } while (pageToken);
  return docs;
}
__name(listSiteContent, "listSiteContent");
function firestoreToPlain(value) {
  if (!value || typeof value !== "object")
    return value;
  if ("stringValue" in value)
    return value.stringValue;
  if ("integerValue" in value)
    return value.integerValue;
  if ("doubleValue" in value)
    return value.doubleValue;
  if ("booleanValue" in value)
    return value.booleanValue;
  if ("nullValue" in value)
    return null;
  if ("timestampValue" in value)
    return value.timestampValue;
  if ("arrayValue" in value)
    return (value.arrayValue.values || []).map(firestoreToPlain);
  if ("mapValue" in value)
    return Object.fromEntries(Object.entries(value.mapValue.fields || {}).map(([k, v]) => [k, firestoreToPlain(v)]));
  return value;
}
__name(firestoreToPlain, "firestoreToPlain");
function containsReference(value, fileId, imageUrl) {
  if (value == null)
    return false;
  if (typeof value === "string") {
    if (fileId && value === fileId)
      return true;
    if (imageUrl && value.split("?")[0] === imageUrl.split("?")[0])
      return true;
    return false;
  }
  if (Array.isArray(value))
    return value.some((v) => containsReference(v, fileId, imageUrl));
  if (typeof value === "object")
    return Object.values(value).some((v) => containsReference(v, fileId, imageUrl));
  return false;
}
__name(containsReference, "containsReference");
async function isReferenced(fileId, imageUrl, env) {
  const docs = await listSiteContent(env);
  return docs.some((doc) => containsReference(firestoreToPlain(doc.fields || {}), fileId, imageUrl));
}
__name(isReferenced, "isReferenced");
async function deleteImageKitFile(fileId, env) {
  const metadataResponse = await fetch(IMAGEKIT_API + "/files/" + encodeURIComponent(fileId), {
    headers: { "Authorization": basicAuth(env) }
  });
  if (metadataResponse.status === 404)
    return { deleted: true, alreadyMissing: true };
  if (!metadataResponse.ok)
    throw new Error("ImageKit file verification failed (" + metadataResponse.status + ").");
  const metadata = await metadataResponse.json();
  const filePath = String(metadata.filePath || "");
  if (filePath !== "/parish-media" && !filePath.startsWith("/parish-media/")) {
    throw new Error("Refusing to delete a file outside the parish media folder.");
  }
  const response = await fetch(IMAGEKIT_API + "/files/" + encodeURIComponent(fileId), {
    method: "DELETE",
    headers: { "Authorization": basicAuth(env) }
  });
  if (response.status === 404)
    return { deleted: true, alreadyMissing: true };
  if (!response.ok)
    throw new Error("ImageKit delete failed (" + response.status + ").");
  return { deleted: true };
}
__name(deleteImageKitFile, "deleteImageKitFile");
async function handleRequest(request, env) {
  const origin = request.headers.get("Origin") || "";
  if (request.method === "OPTIONS")
    return new Response(null, { status: 204, headers: cors(origin) });
  const url = new URL(request.url);
  const isHeaderlessAndroidRequest =
  (!origin || origin === "null" || origin === "file://") &&
  request.method === "POST" && (
    url.pathname === "/register-device" ||
    url.pathname === "/notify-content" ||
    url.pathname === "/notify-prayer-reply" ||
    url.pathname === "/notification-badge" ||
    url.pathname === "/upload-auth"
);
  if (!ALLOWED_ORIGINS.has(origin) && !isHeaderlessAndroidRequest)
    return json({ error: "Forbidden origin." }, 403, origin);
  if (request.method !== "POST")
    return json({ error: "Method not allowed" }, 405, origin);
  const clientIp = request.headers.get("CF-Connecting-IP") || "unknown";
  const ipLimit = await enforceRateLimit(env, "ip:" + clientIp, "requests", 180, 6e4);
  if (!ipLimit.allowed)
    return json({ error: "Too many requests. Please wait and try again." }, 429, origin);
  const declaredLength = Number(request.headers.get("Content-Length") || 0);
  if (declaredLength > 512 * 1024)
    return json({ error: "Request body is too large." }, 413, origin);
  const actualLength = (await request.clone().arrayBuffer()).byteLength;
  if (actualLength > 512 * 1024)
    return json({ error: "Request body is too large." }, 413, origin);
  if (url.pathname === "/register-device")
    return registerDevice(request, env, origin);
  if (url.pathname === "/notify-prayer-reply")
    return notifyPrayerReply(request, env, origin);
  if (url.pathname === "/notify-content")
    return notifyContentUpdate(request, env, origin);
  if (url.pathname === "/notification-badge") {
    const auth = await lookupFirebaseUser(request, env);
    if (auth?.error)
      return json({ error: auth.error }, 401, origin);
    if (!auth)
      return json({ error: "Please sign in first." }, 401, origin);
    const badgeLimit = await enforceRateLimit(env, "user:" + auth.user.localId, "badge", 90, 6e4);
    if (!badgeLimit.allowed)
      return json({ error: "Too many notification requests. Please wait and try again." }, 429, origin);
    let body;
    try {
      body = await request.json();
    } catch {
      return json({ error: "Invalid JSON body." }, 400, origin);
    }
    if (body.action === "read") {
      if (!Array.isArray(body.ids) || body.ids.length > 450 || body.ids.some((id) => typeof id !== "string" || !/^[A-Za-z0-9_-]{8,150}$/.test(id)))
        return json({ error: "Invalid notification IDs." }, 400, origin);
      return json(await badgeCounterRequest(env, auth.user.localId, "read", body.ids), 200, origin);
    }
    if (body.action === "get")
      return json(await badgeCounterRequest(env, auth.user.localId, "get"), 200, origin);
    return json({ error: "Invalid badge action." }, 400, origin);
  }
  const priestCheck = await verifyPriest(request, env);
  if (!priestCheck.ok)
    return json({ error: priestCheck.error }, 403, origin);
  const adminLimit = await enforceRateLimit(env, "user:" + priestCheck.uid, "admin-actions", 20, 6e4);
  if (!adminLimit.allowed)
    return json({ error: "Too many administrative requests. Please wait and try again." }, 429, origin);
  if (url.pathname === "/upload-auth") {
    const uploadLimit = await enforceRateLimit(env, "user:" + priestCheck.uid, "media-upload-auth", 5, 6e4);
    if (!uploadLimit.allowed)
      return json({ error: "Upload authorization limit reached. Please wait before uploading again." }, 429, origin);
    return json(await uploadAuth(env), 200, origin);
  }
  if (url.pathname === "/delete-file") {
    let body;
    try {
      body = await request.json();
    } catch {
      return json({ error: "Invalid JSON body." }, 400, origin);
    }
    const fileId = String(body.fileId || "").trim();
    const imageUrl = String(body.url || "").trim();
    if (!/^[A-Za-z0-9_-]{8,100}$/.test(fileId))
      return json({ error: "Invalid ImageKit file ID." }, 400, origin);
    if (await isReferenced(fileId, imageUrl, env))
      return json({ deleted: false, kept: true, reason: "This photo is still referenced by published parish content." }, 200, origin);
    return json(await deleteImageKitFile(fileId, env), 200, origin);
  }
  return json({ error: "Not found" }, 404, origin);
}
__name(handleRequest, "handleRequest");
async function cleanupExpiredFiles(env) {
  const now = (/* @__PURE__ */ new Date()).toISOString().slice(0, 10).replace(/-/g, "");
  let next = 0, deleted = 0, kept = 0;
  do {
    const url = new URL(IMAGEKIT_API + "/files");
    url.searchParams.set("path", "/parish-media");
    url.searchParams.set("limit", "1000");
    url.searchParams.set("skip", String(next));
    const response = await fetch(url, { headers: { "Authorization": basicAuth(env) } });
    if (!response.ok)
      throw new Error("ImageKit file listing failed (" + response.status + ").");
    const files = await response.json();
    if (!Array.isArray(files) || !files.length)
      break;
    for (const file of files) {
      const tags = Array.isArray(file.tags) ? file.tags : [];
      const rule = tags.find((tag) => /^parish_delete_after_\d{8}$/.test(tag));
      if (!rule || rule.slice(-8) > now || !file.fileId)
        continue;
      if (await isReferenced(file.fileId, file.url || "", env)) {
        kept++;
        continue;
      }
      await deleteImageKitFile(file.fileId, env);
      deleted++;
    }
    next += files.length;
    if (files.length < 1e3)
      break;
  } while (next < 1e4);
  return { deleted, kept };
}
__name(cleanupExpiredFiles, "cleanupExpiredFiles");
var cloudflare_worker_default = {
  async fetch(request, env) {
    try {
      return await handleRequest(request, env);
    } catch {
      console.error("Parish API request failed; internal error details suppressed.");
      const origin = request.headers.get("Origin") || "";
      return json({ error: "The request could not be completed. Please try again." }, 500, origin);
    }
  },
  async scheduled(controller, env, ctx) {
    ctx.waitUntil(cleanupExpiredFiles(env).catch(() => console.error("Scheduled media cleanup failed; internal error details suppressed.")));
  }
};
export {
  NotificationBadgeCounter,
  cloudflare_worker_default as default
};
//# sourceMappingURL=cloudflare-worker.js.map