const ALLOWED_ORIGINS = new Set(["https://danatstores-wq.github.io", "null"]);
const PROJECT_ID = "notre-dame-du-secours";
const PRIEST_EMAIL = "notredamedusecours5@gmail.com";
const MAX_FILE_SIZE = { image: 8 * 1024 * 1024, audio: 20 * 1024 * 1024, video: 100 * 1024 * 1024 };
// Complete Firestore media-bearing data map audited from index.html and firestore.rules.
const ROOT_COLLECTIONS = ["siteContent", "prayerRequests", "users"];
const USER_SUBCOLLECTIONS = ["devices"];
const PERMANENT_MEDIA_SECTIONS = new Set(["prayer", "prayers", "prayerlibrary", "prayer-library", "library"]);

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
function json(data, status, origin) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { "Content-Type": "application/json; charset=utf-8", ...corsHeaders(origin) }
  });
}
function safeName(name) {
  return String(name || "upload").normalize("NFKD").replace(/[^a-zA-Z0-9._-]+/g, "-").replace(/^-+|-+$/g, "").slice(-100) || "upload";
}
function safeSection(section) {
  const value = String(section || "parish").replace(/[^a-zA-Z0-9_-]/g, "").slice(0, 40);
  return value || "parish";
}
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
  if (user.email !== PRIEST_EMAIL || user.emailVerified !== true || user.disabled === true) {
    throw new Error("Only the verified parish priest can manage media.");
  }
  return { token: match[1], user };
}
function mediaKeyFromInput(fileId, url) {
  let key = String(fileId || "").trim();
  if (url) {
    let parsed;
    try { parsed = new URL(url); } catch { throw new Error("Invalid media URL."); }
    if (parsed.protocol !== "https:" || parsed.hostname !== "notre-dame-media-api-r2-migration.notredamedusecours5.workers.dev" ||
        parsed.username || parsed.password || !parsed.pathname.startsWith("/media/")) throw new Error("Invalid media URL.");
    let urlKey;
    try { urlKey = decodeURIComponent(parsed.pathname.slice("/media/".length)); }
    catch { throw new Error("Invalid media URL encoding."); }
    if (key && key !== urlKey) throw new Error("The media URL and file ID do not match.");
    key = key || urlKey;
  }
  if (!key || key.includes("..") || key.includes("\\") || key.startsWith("/") ||
      !/^[a-zA-Z0-9_-]+\/[a-zA-Z0-9._-]+$/.test(key)) throw new Error("Invalid media file ID.");
  return key;
}
async function listAllDocuments(collectionPath, token) {
  const documents = [];
  let pageToken = "";
  do {
    const params = new URLSearchParams({ pageSize: "1000" });
    if (pageToken) params.set("pageToken", pageToken);
    const path = collectionPath + "?" + params.toString();
    const response = await fetch("https://firestore.googleapis.com/v1/projects/" + PROJECT_ID +
      "/databases/(default)/documents/" + path, { headers: { Authorization: "Bearer " + token } });
    if (!response.ok) throw new Error("Could not complete the Firestore media-reference scan (HTTP " + response.status + "). File was retained.");
    const result = await response.json();
    documents.push(...(result.documents || []));
    pageToken = result.nextPageToken || "";
  } while (pageToken);
  return documents;
}
function documentContainsMediaKey(document, key) {
  return JSON.stringify(document).includes(key);
}
async function isReferenced(key, token) {
  const docsByCollection = new Map();
  for (const collectionName of ROOT_COLLECTIONS) {
    docsByCollection.set(collectionName, await listAllDocuments(collectionName, token));
  }
  for (const collectionName of ROOT_COLLECTIONS) {
    for (const document of docsByCollection.get(collectionName)) {
      if (documentContainsMediaKey(document, key)) return true;
    }
  }
  // Scan every page of each user's devices subcollection. notificationInbox is
  // intentionally excluded because Firestore rules allow owners, not the priest, to read
  // other users' inboxes. The current notification Worker writes only routing fields and
  // (for legacy announcements) ImageKit voice-note URLs there, never R2 object keys.
  for (const userDocument of docsByCollection.get("users")) {
    const match = String(userDocument.name || "").match(/\/documents\/users\/([^/]+)$/);
    if (!match) throw new Error("Firestore returned an unexpected user document path. File was retained.");
    const uid = match[1];
    for (const subcollection of USER_SUBCOLLECTIONS) {
      const nested = await listAllDocuments("users/" + encodeURIComponent(uid) + "/" + subcollection, token);
      for (const document of nested) {
        if (documentContainsMediaKey(document, key)) return true;
      }
    }
  }
  return false;
}
async function upload(request, env) {
  const { user } = await verifyPriest(request, env);
  const form = await request.formData();
  const file = form.get("file");
  const kind = String(form.get("kind") || "");
  if (!(file instanceof File) || !Object.hasOwn(MAX_FILE_SIZE, kind)) throw new Error("Invalid upload request.");
  if (file.size <= 0 || file.size > MAX_FILE_SIZE[kind]) throw new Error("File is empty or exceeds the size limit.");
  if (kind === "image" && !file.type.startsWith("image/")) throw new Error("The selected file is not an image.");
  if (kind === "audio" && !file.type.startsWith("audio/")) throw new Error("The selected file is not audio.");
  if (kind === "video" && !file.type.startsWith("video/")) throw new Error("The selected file is not a video.");
  const section = safeSection(form.get("section"));
  const contentDate = String(form.get("contentDate") || "").trim();
  if (contentDate && (!/^\\d{4}-\\d{2}-\\d{2}$/.test(contentDate) || Number.isNaN(Date.parse(contentDate)) || new Date(contentDate + "T00:00:00Z").toISOString().slice(0, 10) !== contentDate)) {
    throw new Error("Invalid content date.");
  }
  const key = section + "/" + crypto.randomUUID() + "-" + safeName(file.name);
  const customMetadata = { originalName: safeName(file.name), kind, uploadedBy: user.email };
  if (contentDate) {
    customMetadata.contentDate = contentDate;
    customMetadata.contentDateField = section.toLowerCase() === "announcements" ? "expiresOn" : "contentDate";
  }
  await env.MEDIA_BUCKET.put(key, file.stream(), {
    httpMetadata: { contentType: file.type || "application/octet-stream", cacheControl: "public, max-age=31536000, immutable" },
    customMetadata
  });
  return { url: "https://notre-dame-media-api-r2-migration.notredamedusecours5.workers.dev/media/" + key, fileId: key, name: file.name, type: kind, mimeType: file.type || "" };
}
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
  // Require a complete scan of all configured media-bearing collections and users'
  // devices subcollections. Any Firestore error aborts deletion.
  if (await isReferenced(key, token)) {
    return json({ deleted: false, retained: true, reason: "referenced", message: "This media is still referenced by parish content and was retained." }, 409, request.headers.get("Origin") || "");
  }
  // A second immediate scan narrows the window for a concurrent CMS save.
  if (await isReferenced(key, token)) {
    return json({ deleted: false, retained: true, reason: "referenced", message: "This media is still referenced by parish content and was retained." }, 409, request.headers.get("Origin") || "");
  }
  await env.MEDIA_BUCKET.delete(key);
  return json({ deleted: true, retained: false, fileId: key, message: "Unreferenced media deleted." }, 200, request.headers.get("Origin") || "");
}

export default {
  async fetch(request, env) {
    const origin = request.headers.get("Origin") || "";
    if (request.method === "OPTIONS") return new Response(null, { status: 204, headers: corsHeaders(origin) });
    const url = new URL(request.url);
    try {
      if (request.method === "POST" && url.pathname === "/upload") {
        const result = await upload(request, env);
        return json(result, 200, origin);
      }
      if (request.method === "POST" && url.pathname === "/delete") return await deleteMedia(request, env);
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
          if (start === null) { const suffix = end; if (!suffix || suffix <= 0) return json({ error: "Invalid byte range." }, 416, origin); start = Math.max(0, size - suffix); end = size - 1; }
          else if (end === null || end >= size) end = size - 1;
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
      return json({ error: "Not found." }, 404, origin);
    } catch (error) {
      const message = String(error?.message || "Request failed.");
      const status = /Authentication required|Invalid or expired|Only the verified/.test(message) ? 401 : /missing FIREBASE_WEB_API_KEY/.test(message) ? 503 : 400;
      return json({ error: message }, status, origin);
    }
  }
};
