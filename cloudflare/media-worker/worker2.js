var __defProp = Object.defineProperty;
var __name = (target, value) => __defProp(target, "name", { value, configurable: true });

// worker.js
var ALLOWED_ORIGINS = /* @__PURE__ */ new Set(["https://danatstores-wq.github.io", "null"]);
var PROJECT_ID = "notre-dame-du-secours";
var PRIEST_EMAILS = new Set(["notredamedusecours5@gmail.com", "abikhair2020@gmail.com"]);
var ROOT_COLLECTIONS = ["siteContent", "prayerRequests", "users"];
var USER_SUBCOLLECTIONS = ["devices"];
var PERMANENT_MEDIA_SECTIONS = /* @__PURE__ */ new Set(["prayer", "prayers", "prayerlibrary", "prayer-library", "library"]);
function corsHeaders(origin) {
  const headers = {
    "Access-Control-Allow-Methods": "GET,POST,OPTIONS",
    "Access-Control-Allow-Headers": "Authorization,Content-Type,Range",
    "Access-Control-Expose-Headers": "Content-Length,Content-Range,Accept-Ranges,ETag",
    "Access-Control-Max-Age": "86400",
    "Vary": "Origin"
  };
  if (ALLOWED_ORIGINS.has(origin)) headers["Access-Control-Allow-Origin"] = origin;
  return headers;
}
__name(corsHeaders, "corsHeaders");
function json(data, status, origin) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { "Content-Type": "application/json; charset=utf-8", ...corsHeaders(origin) }
  });
}
__name(json, "json");
function safeName(name) {
  return String(name || "upload").normalize("NFKD").replace(/[^a-zA-Z0-9._-]+/g, "-").replace(/^-+|-+$/g, "").slice(-100) || "upload";
}
__name(safeName, "safeName");
function safeSection(section) {
  const value = String(section || "parish").replace(/[^a-zA-Z0-9_-]/g, "").slice(0, 40);
  return value || "parish";
}
__name(safeSection, "safeSection");
async function verifyPriest(request, env) {
  const header = request.headers.get("Authorization") || "";
  const match = header.match(/^Bearer\s+(.+)$/i);
  if (!match) throw new Error("Authentication required.");
  if (!env.FIREBASE_WEB_API_KEY) throw new Error("Worker is missing FIREBASE_WEB_API_KEY.");
  const response = await fetch("https://identitytoolkit.googleapis.com/v1/accounts:lookup?key=" + encodeURIComponent(env.FIREBASE_WEB_API_KEY), {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ idToken: match[1] })
  });
  const result = await response.json().catch(() => ({}));
  const user = result.users?.[0];
  if (!response.ok || !user) throw new Error("Invalid or expired Firebase sign-in.");
  if (!PRIEST_EMAILS.has(String(user.email || "").toLowerCase()) || user.emailVerified !== true || user.disabled === true) {
    throw new Error("Only the verified parish priest can manage media.");
  }
  return { token: match[1], user };
}
__name(verifyPriest, "verifyPriest");
function mediaKeyFromInput(fileId, url) {
  let key = String(fileId || "").trim();
  if (url) {
    let parsed;
    try {
      parsed = new URL(url);
    } catch {
      throw new Error("Invalid media URL.");
    }
    if (parsed.protocol !== "https:" || parsed.hostname !== "notre-dame-media-api-r2-migration.notredamedusecours5.workers.dev" || parsed.username || parsed.password || !parsed.pathname.startsWith("/media/")) throw new Error("Invalid media URL.");
    let urlKey;
    try {
      urlKey = decodeURIComponent(parsed.pathname.slice("/media/".length));
    } catch {
      throw new Error("Invalid media URL encoding.");
    }
    if (key && key !== urlKey) throw new Error("The media URL and file ID do not match.");
    key = key || urlKey;
  }
  if (!key || key.includes("..") || key.includes("\\") || key.startsWith("/") || !/^[a-zA-Z0-9_-]+\/[a-zA-Z0-9._-]+$/.test(key)) throw new Error("Invalid media file ID.");
  return key;
}
__name(mediaKeyFromInput, "mediaKeyFromInput");
async function listAllDocuments(collectionPath, token) {
  const documents = [];
  let pageToken = "";
  do {
    const params = new URLSearchParams({ pageSize: "1000" });
    if (pageToken) params.set("pageToken", pageToken);
    const path = collectionPath + "?" + params.toString();
    const response = await fetch("https://firestore.googleapis.com/v1/projects/" + PROJECT_ID + "/databases/(default)/documents/" + path, { headers: { Authorization: "Bearer " + token } });
    if (!response.ok) throw new Error("Could not complete the Firestore media-reference scan (HTTP " + response.status + "). File was retained.");
    const result = await response.json();
    documents.push(...result.documents || []);
    pageToken = result.nextPageToken || "";
  } while (pageToken);
  return documents;
}
__name(listAllDocuments, "listAllDocuments");
function documentContainsMediaKey(document, key) {
  return JSON.stringify(document).includes(key);
}
__name(documentContainsMediaKey, "documentContainsMediaKey");
async function loadMediaReferenceSnapshot(token) {
  const docsByCollection = /* @__PURE__ */ new Map();
  for (const collectionName of ROOT_COLLECTIONS) {
    docsByCollection.set(collectionName, await listAllDocuments(collectionName, token));
  }
  const deviceDocuments = [];
  for (const userDocument of docsByCollection.get("users")) {
    const match = String(userDocument.name || "").match(/\/documents\/users\/([^/]+)$/);
    if (!match) throw new Error("Firestore returned an unexpected user document path. File was retained.");
    for (const subcollection of USER_SUBCOLLECTIONS) {
      deviceDocuments.push(...await listAllDocuments("users/" + encodeURIComponent(match[1]) + "/" + subcollection, token));
    }
  }
  return { docsByCollection, deviceDocuments };
}
__name(loadMediaReferenceSnapshot, "loadMediaReferenceSnapshot");
async function isReferenced(key, token, snapshot) {
  const referenceData = snapshot || await loadMediaReferenceSnapshot(token);
  for (const collectionName of ROOT_COLLECTIONS) {
    for (const document of referenceData.docsByCollection.get(collectionName)) {
      if (documentContainsMediaKey(document, key)) return true;
    }
  }
  for (const document of referenceData.deviceDocuments) {
    if (documentContainsMediaKey(document, key)) return true;
  }
  return false;
}
__name(isReferenced, "isReferenced");
async function upload(request, env) {
  const { user } = await verifyPriest(request, env);
  const form = await request.formData();
  const file = form.get("file");
  const kind = String(form.get("kind") || "");
  if (!(file instanceof File) || !["image", "audio", "video", "pdf"].includes(kind)) throw new Error("Invalid upload request.");
  if (file.size <= 0) throw new Error("The selected file is empty.");
  if (kind === "image" && !file.type.startsWith("image/")) throw new Error("The selected file is not an image.");
  if (kind === "audio" && !file.type.startsWith("audio/")) throw new Error("The selected file is not audio.");
  if (kind === "video" && !file.type.startsWith("video/")) throw new Error("The selected file is not a video.");
  if (kind === "pdf" && (file.type !== "application/pdf" || file.size > 25 * 1024 * 1024)) throw new Error("PDF files must be valid application/pdf files no larger than 25 MB.");
  const section = safeSection(form.get("section"));
  if (kind === "pdf" && !["announcements", "parish-life"].includes(section.toLowerCase())) throw new Error("PDF files can only be uploaded to announcements or parish life.");
  const contentDate = String(form.get("contentDate") || "").trim();
  if (contentDate && (!/^\d{4}-\d{2}-\d{2}$/.test(contentDate) || Number.isNaN(Date.parse(contentDate)) || (/* @__PURE__ */ new Date(contentDate + "T00:00:00Z")).toISOString().slice(0, 10) !== contentDate)) {
    throw new Error("Invalid content date.");
  }
  const key = section + "/" + crypto.randomUUID() + "-" + safeName(file.name);
  const customMetadata = { originalName: safeName(file.name), kind, uploadedBy: user.email };
  if (contentDate) {
    customMetadata.contentDate = contentDate;
    customMetadata.contentDateField = section.toLowerCase() === "announcements" ? "expiresOn" : "contentDate";
  }
  const guard = env.STORAGE_GUARD.get(env.STORAGE_GUARD.idFromName("parish-media-capacity"));
  const guardHeaders = {
    "X-Media-Key": key,
    "X-Media-Size": String(file.size),
    "X-Media-Type": file.type || "application/octet-stream",
    "X-Media-Name": safeName(file.name),
    "X-Media-Kind": kind,
    "X-Media-Uploaded-By": String(user.email || ""),
    "X-Media-Content-Date": contentDate,
    "X-Media-Content-Date-Field": contentDate ? section.toLowerCase() === "announcements" ? "expiresOn" : "contentDate" : ""
  };
  const stored = await guard.fetch("https://storage-guard/upload", {
    method: "POST",
    headers: guardHeaders,
    body: file.stream()
  });
  const storedResult = await stored.json().catch(() => ({}));
  if (!stored.ok) throw new Error(storedResult.error || "R2 storage limit check failed.");
  return { url: "https://notre-dame-media-api-r2-migration.notredamedusecours5.workers.dev/media/" + key, fileId: key, name: file.name, type: kind, mimeType: file.type || "", storage: storedResult.storage };
}
__name(upload, "upload");
async function deleteMedia(request, env) {
  const { token } = await verifyPriest(request, env);
  const body = await request.json().catch(() => ({}));
  const key = mediaKeyFromInput(body.fileId, body.url);
  const section = key.split("/")[0].toLowerCase();
  if (PERMANENT_MEDIA_SECTIONS.has(section)) {
    return json({ deleted: false, retained: true, reason: "permanent_media", message: "Permanent prayer-library media is protected." }, 409, request.headers.get("Origin") || "");
  }
  const object = await env.MEDIA_BUCKET.head(key);
  if (!object) return json({ deleted: false, retained: true, reason: "not_found", message: "Media object was not found; nothing was deleted." }, 404, request.headers.get("Origin") || "");
  if (await isReferenced(key, token)) {
    return json({ deleted: false, retained: true, reason: "referenced", message: "This media is still referenced by parish content and was retained." }, 409, request.headers.get("Origin") || "");
  }
  if (await isReferenced(key, token)) {
    return json({ deleted: false, retained: true, reason: "referenced", message: "This media is still referenced by parish content and was retained." }, 409, request.headers.get("Origin") || "");
  }
  await env.MEDIA_BUCKET.delete(key);
  return json({ deleted: true, retained: false, fileId: key, message: "Unreferenced media deleted." }, 200, request.headers.get("Origin") || "");
}
__name(deleteMedia, "deleteMedia");
function testPage(env) {
  const html = '<!doctype html>\n<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">\n<title>Notre-Dame R2 safe-delete test</title>\n<style>\nbody{font:16px system-ui,sans-serif;max-width:720px;margin:32px auto;padding:0 16px;color:#173b2d}\nsection{border:1px solid #cbd8d0;border-radius:12px;padding:16px;margin:16px 0}\ninput,button{font:inherit;padding:10px;margin:6px 0;max-width:100%}\nbutton{border:0;border-radius:8px;background:#18583d;color:white;cursor:pointer}\nbutton:disabled{opacity:.5}.danger{background:#a12e2e}\n#result{white-space:pre-wrap;overflow-wrap:anywhere;background:#f2f5f3;padding:12px;border-radius:8px;min-height:48px}\n</style></head><body>\n<h1>Notre-Dame R2 safe-delete test</h1>\n<p>This page is served by the migration media Worker in the existing Notre-Dame-du-Secours project. It does not publish parish content or touch the production media Worker.</p>\n<section><h2>1. Verified parish priest sign-in</h2>\n<input id="email" type="email" autocomplete="username" placeholder="Parish priest email"><br>\n<input id="password" type="password" autocomplete="current-password" placeholder="Password"><br>\n<button id="signin">Sign in</button> <button id="signout">Sign out</button><p id="auth">Not signed in</p>\n</section>\n<section><h2>2. Upload disposable media</h2>\n<label for="kind">Media type</label><br>\n<select id="kind"><option value="image">Photo</option><option value="audio">Audio</option><option value="video">Video</option></select><br>\n<input id="file" type="file" accept="image/*"><br>\n<button id="upload" disabled>Upload temporary media to R2</button>\n<p id="preview"></p>\n</section>\n<section><h2>3. Delete that test media from R2</h2>\n<p>The Worker checks Firestore references twice and refuses deletion if the object is still referenced.</p>\n<button id="delete" class="danger" disabled>Delete test photo from R2</button>\n</section>\n<section><h2>Worker response</h2><div id="result">Sign in to begin.</div></section>\n<script type="module">\nimport {initializeApp} from "https://www.gstatic.com/firebasejs/10.14.1/firebase-app.js";\nimport {getAuth,onAuthStateChanged,signInWithEmailAndPassword,signOut} from "https://www.gstatic.com/firebasejs/10.14.1/firebase-auth.js";\nconst app=initializeApp({apiKey:"__API_KEY__",authDomain:"notre-dame-du-secours.firebaseapp.com",projectId:"notre-dame-du-secours"});\nconst auth=getAuth(app),$=id=>document.getElementById(id),say=x=>$("result").textContent=typeof x==="string"?x:JSON.stringify(x,null,2);\nlet object=null,busy=false;\nfunction controls(){$("upload").disabled=busy||!auth.currentUser;$("delete").disabled=busy||!auth.currentUser||!object;}\nonAuthStateChanged(auth,user=>{$("auth").textContent=user?"Signed in as "+user.email+" (email verified: "+user.emailVerified+")":"Not signed in";if(!user){object=null;$("preview").textContent="";}controls();});\n$("kind").onchange=()=>{const kind=$("kind").value;$("file").accept=kind==="image"?"image/*":kind==="audio"?"audio/*":"video/*";$("file").value="";$("preview").textContent="";object=null;controls();};\n$("signin").onclick=async()=>{try{await signInWithEmailAndPassword(auth,$("email").value,$("password").value);}catch(e){say({stage:"sign-in",error:e.code||e.message});}};\n$("signout").onclick=async()=>{try{await signOut(auth);}catch(e){say({stage:"sign-out",error:e.message});}};\n$("upload").onclick=async()=>{\n try{\n  const file=$("file").files[0],kind=$("kind").value;if(!file)throw Error("Choose a file first.");\n  if(!file.type.startsWith(kind+"/"))throw Error("Choose a valid "+kind+" file.");\n  busy=true;controls();say("Uploading temporary "+kind+" to R2\u2026");\n  const token=await auth.currentUser.getIdToken(true),form=new FormData();\n  form.append("file",file);form.append("kind",kind);form.append("section","migration-test");\n  const response=await fetch("/upload",{method:"POST",headers:{Authorization:"Bearer "+token},body:form});\n  const body=await response.json().catch(()=>({error:"Non-JSON Worker response"}));\n  say({stage:"upload",httpStatus:response.status,response:body});\n  if(!response.ok)throw Error(body.error||"Upload failed");\n  if(!body.fileId||!body.url)throw Error("Worker response did not include fileId and url");\n  object={fileId:body.fileId,url:body.url};\n  const player=document.createElement(kind==="image"?"img":kind);player.src=body.url;if(kind==="image"){player.alt="Temporary R2 test photo";player.style.maxHeight="260px";}else{player.controls=true;player.preload="metadata";player.style.width="100%";if(kind==="video")player.style.maxHeight="360px";}player.style.maxWidth="100%";$("preview").replaceChildren(player);\n }catch(e){say({stage:"upload",error:e.message});}\n finally{busy=false;controls();}\n};\n$("delete").onclick=async()=>{\n try{\n  if(!object)throw Error("Upload temporary media first.");\n  if(!confirm("Delete only this temporary test media from the R2 bucket?"))return;\n  busy=true;controls();say("Calling the migration Worker safe-delete endpoint\u2026");\n  const token=await auth.currentUser.getIdToken(true);\n  const response=await fetch("/delete",{method:"POST",headers:{"Content-Type":"application/json",Authorization:"Bearer "+token},body:JSON.stringify(object)});\n  const body=await response.json().catch(()=>({error:"Non-JSON Worker response"}));\n  say({stage:"safe-delete",httpStatus:response.status,response:body});\n  if(!response.ok||body.deleted!==true)throw Error(body.message||body.error||"Worker did not confirm deletion");\n  object=null;$("preview").textContent="";$("file").value="";\n  say({stage:"safe-delete",httpStatus:response.status,response:body,confirmation:"Worker returned deleted:true. Check the R2 bucket to confirm the object is gone."});\n }catch(e){say({stage:"safe-delete",error:e.message});}\n finally{busy=false;controls();}\n};\n<\/script></body></html>'.replace("__API_KEY__", String(env.FIREBASE_WEB_API_KEY || ""));
  return new Response(html, { status: 200, headers: {
    "Content-Type": "text/html; charset=utf-8",
    "Cache-Control": "no-store",
    "Content-Security-Policy": "default-src 'none'; script-src 'self' 'unsafe-inline' https://www.gstatic.com; style-src 'unsafe-inline'; connect-src 'self' https://identitytoolkit.googleapis.com https://securetoken.googleapis.com https://www.googleapis.com; media-src 'self'; img-src 'self' data:; base-uri 'none'; form-action 'self'; frame-ancestors 'none'"
  } });
}
__name(testPage, "testPage");
var RETENTION_MS = 30 * 24 * 60 * 60 * 1e3;
async function firebaseAdminAccessToken(env) {
  if (!env.FIREBASE_SERVICE_ACCOUNT_JSON) throw new Error("Automatic cleanup is paused: FIREBASE_SERVICE_ACCOUNT_JSON is not configured.");
  const account = JSON.parse(env.FIREBASE_SERVICE_ACCOUNT_JSON);
  if (!account.client_email || !account.private_key) throw new Error("Firebase service-account secret is incomplete.");
  const b64url = /* @__PURE__ */ __name((bytes) => {
    let binary = "";
    for (const byte of bytes) binary += String.fromCharCode(byte);
    return btoa(binary).replace(/=/g, "").replace(/\+/g, "-").replace(/\//g, "_");
  }, "b64url");
  const text64 = /* @__PURE__ */ __name((value) => b64url(new TextEncoder().encode(value)), "text64");
  const now = Math.floor(Date.now() / 1e3);
  const unsigned = text64(JSON.stringify({ alg: "RS256", typ: "JWT" })) + "." + text64(JSON.stringify({
    iss: account.client_email,
    scope: "https://www.googleapis.com/auth/datastore",
    aud: account.token_uri || "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600
  }));
  const pem = account.private_key.replace(/-----BEGIN PRIVATE KEY-----|-----END PRIVATE KEY-----|\s/g, "");
  const keyBytes = Uint8Array.from(atob(pem), (ch) => ch.charCodeAt(0));
  const key = await crypto.subtle.importKey("pkcs8", keyBytes, { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"]);
  const signature = await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(unsigned));
  const assertion = unsigned + "." + b64url(new Uint8Array(signature));
  const tokenResponse = await fetch(account.token_uri || "https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion })
  });
  const tokenBody = await tokenResponse.json().catch(() => ({}));
  if (!tokenResponse.ok || !tokenBody.access_token) throw new Error("Firebase service-account OAuth failed (HTTP " + tokenResponse.status + ").");
  return tokenBody.access_token;
}
__name(firebaseAdminAccessToken, "firebaseAdminAccessToken");
function firestoreTimestamp(document, field) {
  const value = document?.fields?.[field];
  if (value?.timestampValue) return Date.parse(value.timestampValue);
  if (value?.stringValue && /^\d{4}-\d{2}-\d{2}$/.test(value.stringValue)) return Date.parse(value.stringValue + "T00:00:00Z");
  return null;
}
__name(firestoreTimestamp, "firestoreTimestamp");
function firestoreMapField(value, field) {
  return value?.mapValue?.fields?.[field] || null;
}
__name(firestoreMapField, "firestoreMapField");
function firestoreStringField(value, field) {
  const item = firestoreMapField(value, field);
  return item?.stringValue || "";
}
__name(firestoreStringField, "firestoreStringField");
function dateIsPastRetention(value, now) {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(value)) return false;
  const timestamp = Date.parse(value + "T00:00:00Z");
  return Number.isFinite(timestamp) && timestamp + RETENTION_MS <= now;
}
__name(dateIsPastRetention, "dateIsPastRetention");
async function pruneExpiredPublishedContent(token, now) {
  const docs = await listAllDocuments("siteContent", token);
  let announcementsRemoved = 0, parishEventsRemoved = 0;
  for (const document of docs) {
    const docId = String(document.name || "").split("/").pop();
    const payload = document.fields?.payload;
    const fields = payload?.mapValue?.fields;
    if (!fields) continue;
    let changed = false;
    if (docId === "announcements") {
      const array = fields.announcements?.arrayValue;
      if (Array.isArray(array?.values)) {
        const kept = array.values.filter((item) => !dateIsPastRetention(firestoreStringField(item, "expiresOn"), now));
        announcementsRemoved += array.values.length - kept.length;
        if (kept.length !== array.values.length) {
          fields.announcements.arrayValue.values = kept;
          changed = true;
        }
      }
    }
    if (docId === "parishLife") {
      for (const section of ["activities", "galleries", "videos"]) {
        const array = fields[section]?.arrayValue;
        if (!Array.isArray(array?.values)) continue;
        const kept = array.values.filter((item) => {
          const eventDate = firestoreStringField(item, "date") || firestoreStringField(item, "startDate");
          return !dateIsPastRetention(eventDate, now);
        });
        parishEventsRemoved += array.values.length - kept.length;
        if (kept.length !== array.values.length) {
          fields[section].arrayValue.values = kept;
          changed = true;
        }
      }
    }
    if (changed) {
      const url = "https://firestore.googleapis.com/v1/" + document.name + "?updateMask.fieldPaths=payload";
      const response = await fetch(url, {
        method: "PATCH",
        headers: { Authorization: "Bearer " + token, "Content-Type": "application/json" },
        body: JSON.stringify({ fields: { payload } })
      });
      if (!response.ok) throw new Error("Could not prune expired published content (HTTP " + response.status + "). Media cleanup stopped safely.");
    }
  }
  return { announcementsRemoved, parishEventsRemoved };
}
__name(pruneExpiredPublishedContent, "pruneExpiredPublishedContent");
async function deleteExpiredPrayerRequests(token, now) {
  const docs = await listAllDocuments("prayerRequests", token);
  let deleted = 0;
  for (const document of docs) {
    const createdAt = firestoreTimestamp(document, "createdAt");
    if (!Number.isFinite(createdAt) || createdAt + RETENTION_MS > now) continue;
    const response = await fetch("https://firestore.googleapis.com/v1/" + document.name, { method: "DELETE", headers: { Authorization: "Bearer " + token } });
    if (!response.ok && response.status !== 404) throw new Error("Could not delete an expired prayer request (HTTP " + response.status + "). Cleanup stopped safely.");
    deleted++;
  }
  return deleted;
}
__name(deleteExpiredPrayerRequests, "deleteExpiredPrayerRequests");
async function cleanupExpiredR2Media(bucket, token, now) {
  let cursor;
  let scanned = 0, deleted = 0, retainedReferenced = 0, retainedUndated = 0;
  do {
    const page = await bucket.list({ limit: 1e3, cursor, include: ["customMetadata"] });
    let referenceSnapshot = null;
    for (const object of page.objects || []) {
      scanned++;
      const key = object.key || "", section = key.split("/")[0].toLowerCase();
      if (!key || PERMANENT_MEDIA_SECTIONS.has(section)) continue;
      const dateText = object.customMetadata?.contentDate;
      if (!dateText || !/^\d{4}-\d{2}-\d{2}$/.test(dateText)) {
        retainedUndated++;
        continue;
      }
      const baseDate = Date.parse(dateText + "T00:00:00Z");
      if (!Number.isFinite(baseDate) || baseDate + RETENTION_MS > now) continue;
      if (!referenceSnapshot) referenceSnapshot = await loadMediaReferenceSnapshot(token);
      if (await isReferenced(key, token, referenceSnapshot)) {
        retainedReferenced++;
        continue;
      }
      await bucket.delete(key);
      deleted++;
    }
    cursor = page.truncated ? page.cursor : void 0;
  } while (cursor);
  return { scanned, deleted, retainedReferenced, retainedUndated };
}
__name(cleanupExpiredR2Media, "cleanupExpiredR2Media");
async function verifyCleanupAccess(env) {
  const token = await firebaseAdminAccessToken(env);
  const siteDocs = await listAllDocuments("siteContent", token);
  const prayerDocs = await listAllDocuments("prayerRequests", token);
  let objectsScanned = 0;
  let cursor;
  do {
    const page = await env.MEDIA_BUCKET.list({ limit: 1e3, cursor });
    objectsScanned += (page.objects || []).length;
    cursor = page.truncated ? page.cursor : void 0;
  } while (cursor);
  return {
    authentication: "success",
    firestoreRead: "success",
    siteContentDocuments: siteDocs.length,
    prayerRequestDocuments: prayerDocs.length,
    r2Listing: "success",
    r2ObjectsScanned: objectsScanned,
    deletionsPerformed: 0
  };
}
__name(verifyCleanupAccess, "verifyCleanupAccess");
async function runScheduledCleanup(env) {
  const token = await firebaseAdminAccessToken(env), now = Date.now();
  const publishedContent = await pruneExpiredPublishedContent(token, now);
  const prayerRequestsDeleted = await deleteExpiredPrayerRequests(token, now);
  const media = await cleanupExpiredR2Media(env.MEDIA_BUCKET, token, now);
  return { publishedContent, prayerRequestsDeleted, media };
}
__name(runScheduledCleanup, "runScheduledCleanup");
var STORAGE_LIMIT_BYTES = 9e9;
var R2StorageGuard = class {
  static {
    __name(this, "R2StorageGuard");
  }
  constructor(state, env) {
    this.state = state;
    this.env = env;
    this.requestQueue = Promise.resolve();
  }
  async totalBytes() {
    let total = 0;
    let cursor;
    do {
      const page = await this.env.MEDIA_BUCKET.list({ limit: 1e3, cursor });
      for (const object of page.objects || []) total += Number(object.size || 0);
      cursor = page.truncated ? page.cursor : void 0;
    } while (cursor);
    return total;
  }
  async fetch(request) {
    const task = this.requestQueue.then(() => this.handle(request));
    this.requestQueue = task.then(() => void 0, () => void 0);
    return task;
  }
  async handle(request) {
    try {
      if (request.method === "GET" && new URL(request.url).pathname === "/usage") {
        const usedBytes2 = await this.totalBytes();
        return Response.json({
          usedBytes: usedBytes2,
          limitBytes: STORAGE_LIMIT_BYTES,
          remainingBytes: Math.max(0, STORAGE_LIMIT_BYTES - usedBytes2),
          usedPercent: Math.min(100, Math.round(usedBytes2 / STORAGE_LIMIT_BYTES * 1e4) / 100),
          limitLabel: "9 GB"
        });
      }
      if (request.method !== "POST" || new URL(request.url).pathname !== "/upload") {
        return Response.json({ error: "Not found." }, { status: 404 });
      }
      const size = Number(request.headers.get("X-Media-Size") || 0);
      const key = request.headers.get("X-Media-Key") || "";
      if (!Number.isSafeInteger(size) || size <= 0 || !/^[a-zA-Z0-9_-]+\/[a-zA-Z0-9._-]+$/.test(key) || !request.body) {
        return Response.json({ error: "Invalid storage reservation request." }, { status: 400 });
      }
      const usedBytes = await this.totalBytes();
      if (usedBytes + size > STORAGE_LIMIT_BYTES) {
        const remainingBytes = Math.max(0, STORAGE_LIMIT_BYTES - usedBytes);
        return Response.json({
          error: "The parish R2 storage limit of 9 GB would be exceeded. Delete older media before uploading more.",
          reason: "storage_limit_reached",
          usedBytes,
          limitBytes: STORAGE_LIMIT_BYTES,
          remainingBytes
        }, { status: 413 });
      }
      const customMetadata = {
        originalName: request.headers.get("X-Media-Name") || "upload",
        kind: request.headers.get("X-Media-Kind") || "media",
        uploadedBy: request.headers.get("X-Media-Uploaded-By") || ""
      };
      const contentDate = request.headers.get("X-Media-Content-Date") || "";
      if (contentDate) {
        customMetadata.contentDate = contentDate;
        customMetadata.contentDateField = request.headers.get("X-Media-Content-Date-Field") || "contentDate";
      }
      await this.env.MEDIA_BUCKET.put(key, request.body, {
        httpMetadata: {
          contentType: request.headers.get("X-Media-Type") || "application/octet-stream",
          cacheControl: "public, max-age=31536000, immutable"
        },
        customMetadata
      });
      const newUsedBytes = usedBytes + size;
      return Response.json({
        stored: true,
        storage: {
          usedBytes: newUsedBytes,
          limitBytes: STORAGE_LIMIT_BYTES,
          remainingBytes: Math.max(0, STORAGE_LIMIT_BYTES - newUsedBytes),
          usedPercent: Math.min(100, Math.round(newUsedBytes / STORAGE_LIMIT_BYTES * 1e4) / 100),
          limitLabel: "9 GB"
        }
      });
    } catch (error) {
      return Response.json({ error: String(error?.message || "Storage check failed.") }, { status: 500 });
    }
  }
};
var worker_default = {
  async scheduled(controller, env, ctx) {
    ctx.waitUntil(runScheduledCleanup(env).then((result) => {
      console.log("Scheduled 30-day cleanup completed", JSON.stringify(result));
    }).catch((error) => {
      console.error("Scheduled 30-day cleanup stopped safely", String(error?.message || error));
    }));
  },
  async fetch(request, env) {
    const origin = request.headers.get("Origin") || "";
    if (request.method === "OPTIONS") return new Response(null, { status: 204, headers: corsHeaders(origin) });
    const url = new URL(request.url);
    try {
      if (request.method === "GET" && url.pathname === "/cleanup-check") {
        await verifyPriest(request, env);
        const result = await verifyCleanupAccess(env);
        return json(result, 200, origin);
      }
      if (request.method === "GET" && url.pathname === "/test") return testPage(env);
      if (request.method === "POST" && url.pathname === "/upload") {
        const result = await upload(request, env);
        return json(result, 200, origin);
      }
      if (request.method === "POST" && url.pathname === "/delete") return await deleteMedia(request, env);
      if (request.method === "GET" && url.pathname === "/storage") {
        await verifyPriest(request, env);
        const guard = env.STORAGE_GUARD.get(env.STORAGE_GUARD.idFromName("parish-media-capacity"));
        const usage = await guard.fetch("https://storage-guard/usage");
        const result = await usage.json();
        return json(result, usage.status, origin);
      }
      if (request.method === "GET" && url.pathname.startsWith("/media/")) {
        const key = decodeURIComponent(url.pathname.slice("/media/".length));
        if (!key || key.includes("..") || key.includes("\\")) return json({ error: "Invalid media path." }, 400, origin);
        const rangeHeader = request.headers.get("Range");
        let object, status = 200, rangeStart = 0, rangeEnd = 0, fullSize = 0;
        if (rangeHeader) {
          const match = rangeHeader.match(/^bytes=(\d*)-(\d*)$/);
          if (!match) return json({ error: "Invalid byte range." }, 416, origin);
          const full = await env.MEDIA_BUCKET.head(key);
          if (!full) return json({ error: "Media not found." }, 404, origin);
          const size = full.size;
          fullSize = size;
          let start = match[1] ? Number(match[1]) : null;
          let end = match[2] ? Number(match[2]) : null;
          if (start === null) {
            const suffix = end;
            if (!suffix || suffix <= 0) return json({ error: "Invalid byte range." }, 416, origin);
            start = Math.max(0, size - suffix);
            end = size - 1;
          } else if (end === null || end >= size) end = size - 1;
          if (start < 0 || start >= size || end < start) return json({ error: "Range not satisfiable." }, 416, origin);
          rangeStart = start;
          rangeEnd = end;
          object = await env.MEDIA_BUCKET.get(key, { range: { offset: start, length: end - start + 1 } });
          status = 206;
        } else {
          object = await env.MEDIA_BUCKET.get(key);
        }
        if (!object) return json({ error: "Media not found." }, 404, origin);
        const headers = new Headers(corsHeaders(origin));
        object.writeHttpMetadata(headers);
        headers.set("ETag", object.httpEtag);
        headers.set("Cache-Control", "public, max-age=31536000, immutable");
        headers.set("Accept-Ranges", "bytes");
        if (status === 206) {
          headers.set("Content-Range", "bytes " + rangeStart + "-" + rangeEnd + "/" + fullSize);
          headers.set("Content-Length", String(object.size));
        }
        return new Response(object.body, { status, headers });
      }
      if (env.ASSETS) return await env.ASSETS.fetch(request);
      return json({ error: "Not found." }, 404, origin);
    } catch (error) {
      const message = String(error?.message || "Request failed.");
      const status = /Authentication required|Invalid or expired|Only the verified/.test(message) ? 401 : /missing FIREBASE_WEB_API_KEY/.test(message) ? 503 : /storage limit|9 GB|would exceed/i.test(message) ? 413 : 400;
      return json({ error: message }, status, origin);
    }
  }
};
export {
  R2StorageGuard,
  worker_default as default
};
//# sourceMappingURL=worker.js.map
