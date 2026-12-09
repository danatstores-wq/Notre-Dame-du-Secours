import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(here, '../..');
const html = fs.readFileSync(path.join(root, 'index.html'), 'utf8');
const app = fs.readFileSync(path.join(root, 'mobile-app/App.js'), 'utf8');
const appConfig = JSON.parse(fs.readFileSync(path.join(root, 'mobile-app/app.json'), 'utf8'));
const iosUploader = fs.readFileSync(path.join(root, 'ios/NativeParishApp/Sources/ParishImageKitUploader.swift'), 'utf8');
const r2Worker = fs.readFileSync(path.join(root, 'cloudflare/media-worker/worker.js'), 'utf8');

function getParishMediaClickHandler() {
  const marker = "document.addEventListener('click',async function(event){";
  const start = html.indexOf(marker);
  assert.notEqual(start, -1, 'parish media click listener exists');
  const expressionStart = start + "document.addEventListener('click',".length;
  const endMarker = '\n    });\n    function renderParishLife';
  const end = html.indexOf(endMarker, expressionStart);
  assert.notEqual(end, -1, 'parish media click listener has an expected end boundary');
  return html.slice(expressionStart, end).trim() + '}';
}

async function clickNativeButton(className, attribute, url) {
  const sent = [];
  const button = {
    disabled: false,
    textContent: 'Test action',
    getAttribute(name) { return name === attribute ? url : null; },
  };
  const target = {
    closest(selector) { return selector === className ? button : null; },
  };
  const context = {
    document: {},
    window: { ReactNativeWebView: { postMessage(message) { sent.push(JSON.parse(message)); } } },
    navigator: {},
    setTimeout,
    URL,
    File,
    Blob,
    console,
  };
  const handler = vm.runInNewContext('(' + getParishMediaClickHandler() + ')', context);
  assert.equal(typeof handler, 'function', 'click handler is executable');
  await handler({ target });
  return { sent, button };
}

test('Download video button sends the native download message and URL', async () => {
  const url = 'https://ik.imagekit.io/parish/test.mp4';
  const { sent, button } = await clickNativeButton('.parish-video-download', 'data-video', url);
  assert.deepEqual(sent, [{ type: 'DOWNLOAD_PARISH_VIDEO', url }]);
  assert.equal(button.disabled, false, 'button is re-enabled after dispatch');
});

test('Share video button sends the native share message and URL', async () => {
  const url = 'https://ik.imagekit.io/parish/test.mp4';
  const { sent, button } = await clickNativeButton('.parish-video-share', 'data-video', url);
  assert.deepEqual(sent, [{ type: 'SHARE_PARISH_VIDEO', url }]);
  assert.equal(button.disabled, false, 'button is re-enabled after dispatch');
});

test('Download photo button sends the native save message and URL', async () => {
  const url = 'https://ik.imagekit.io/parish/test.jpg';
  const { sent, button } = await clickNativeButton('.parish-photo-save', 'data-image', url);
  assert.deepEqual(sent, [{ type: 'SAVE_PARISH_PHOTO', url }]);
  assert.equal(button.disabled, false, 'button is re-enabled after dispatch');
});

test('Share photo button sends the native share message and URL', async () => {
  const url = 'https://ik.imagekit.io/parish/test.jpg';
  const { sent, button } = await clickNativeButton('.parish-photo-share', 'data-image', url);
  assert.deepEqual(sent, [{ type: 'SHARE_PARISH_PHOTO', url }]);
  assert.equal(button.disabled, false, 'button is re-enabled after dispatch');
});

test('removing a parish photo clears or updates the legacy fileId reference', () => {
  const removal = html.slice(html.indexOf('panel.querySelectorAll("[data-life-image-delete]")'), html.indexOf('panel.querySelectorAll("[data-life-field]")'));
  assert.match(removal, /entry\.fileId=entry\.images\[0\]\?\.fileId\|\|""/);
  assert.match(html, /pendingImageKitDeletes\.push\(\{fileId:removed\.fileId,url:removed\.url\|\|""\}\)/);
});

test('Android native bridge accepts bundled-site messages and routes both video actions', () => {
  assert.match(app, /!webViewReady\.current\s*\|\|\s*\(Platform\.OS !== 'android' && !isTrustedParishUrl\(messageSource\)\)/);
  assert.match(app, /message\.type === 'DOWNLOAD_PARISH_VIDEO' \|\| message\.type === 'SHARE_PARISH_VIDEO'/);
  assert.match(app, /message\.type === 'DOWNLOAD_PARISH_VIDEO' \? 'download' : 'share'/);
  assert.match(app, /handleParishVideo\(message\.url, message\.type === 'DOWNLOAD_PARISH_VIDEO' \? 'download' : 'share'\)/);
});

test('Android native bridge routes both photo actions to their native handlers', () => {
  assert.match(app, /message\.type === 'SAVE_PARISH_PHOTO'/);
  assert.match(app, /message\.type === 'SHARE_PARISH_PHOTO'/);
  assert.match(app, /saveParishPhoto\(message\.url\)/);
  assert.match(app, /shareParishPhoto\(message\.url\)/);
});

test('native photo handlers call gallery-save and file-share APIs', () => {
  assert.match(app, /MediaLibrary\.saveToLibraryAsync\(download\.uri\)/);
  assert.match(app, /Sharing\.shareAsync\(download\.uri/);
});

test('native video handler validates the URL, downloads a non-empty file, and checks HTTP status', () => {
  assert.match(app, /parsed\.protocol !== 'https:'/);
  const videoHandler = app.slice(app.indexOf('const handleParishVideo'), app.indexOf('const saveParishPhoto'));
  assert.ok(videoHandler.includes("parsed.hostname === 'notre-dame-media-api.notredamedusecours5.workers.dev'") && videoHandler.includes(String.raw`/(^|\.)imagekit\.io$/.test(parsed.hostname)`), 'video URL validation accepts R2 and legacy ImageKit hostnames');
  assert.ok((app.match(/parsed\.hostname === 'notre-dame-media-api\.notredamedusecours5\.workers\.dev'/g) || []).length === 4, 'notification voice, video, photo save and photo share accept the R2 host');
  assert.ok((app.match(/notre-dame-media-api-r2-migration\.notredamedusecours5\.workers\.dev/g) || []).length === 4, 'notification voice, video, photo save and photo share accept the migration R2 host');
  assert.ok(videoHandler.includes(String.raw`parsed.pathname.match(/\.(mp4|mov|webm|m4v)$/i)`), 'video extension detection uses a literal dot');
  assert.match(app, /downloadMediaWithProgress\(url, fileUri, 'Downloading parish video/);
  assert.match(app, /download\.status < 200 \|\| download\.status >= 300/);
  assert.match(app, /FileSystem\.getInfoAsync\(download\.uri\)/);
  assert.match(app, /!fileInfo\.exists \|\| !fileInfo\.size/);
});

test('native video share and gallery-save paths call their platform APIs', () => {
  assert.match(app, /Sharing\.isAvailableAsync\(\)/);
  assert.match(app, /Sharing\.shareAsync\(download\.uri/);
  assert.doesNotMatch(app, /MediaLibrary\.requestPermissionsAsync\(false, \['video'\]\)/);
  assert.match(app, /MediaLibrary\.saveToLibraryAsync\(download\.uri\)/);
});


test('Android gallery save uses save-only media APIs and blocks broad Android 13+ read permissions', () => {
  const blocked = appConfig.expo.android.blockedPermissions || [];
  assert.ok(appConfig.expo.android.permissions.includes('android.permission.RECORD_AUDIO'), 'microphone access remains available for priest voice notes');
  for (const permission of ['android.permission.READ_MEDIA_IMAGES', 'android.permission.READ_MEDIA_VIDEO', 'android.permission.READ_MEDIA_AUDIO', 'android.permission.READ_MEDIA_VISUAL_USER_SELECTED']) {
    assert.ok(blocked.includes(permission), 'blocked permission: ' + permission);
  }
  const mediaPlugin = appConfig.expo.plugins.find((entry) => Array.isArray(entry) && entry[0] === 'expo-media-library');
  assert.deepEqual(mediaPlugin[1].granularPermissions, []);
  assert.equal(app.includes("MediaLibrary.requestPermissionsAsync(false, ['photo'])"), false);
  assert.ok(app.includes('MediaLibrary.saveToLibraryAsync(download.uri)'));
});

test('native photo and video downloads expose visible percentage progress', () => {
  assert.match(app, /FileSystem\.createDownloadResumable\(url, fileUri, \{\}, \(progress\) =>/);
  assert.match(app, /setMediaDownloadProgress\(\{ label, percent \}\)/);
  assert.match(app, /downloadOverlay/);
  assert.match(app, /mediaDownloadProgress\.percent \+ '%' /);
  assert.match(app, /Downloading parish video/);
  assert.match(app, /Downloading parish photo/);
});

test('R2 delete queue deduplicates repeated file references and requires Worker confirmation', () => {
  const helper = html.slice(html.indexOf('async function deleteUnreferencedImageKitFiles()'), html.indexOf('const prayerAdminLabels'));
  assert.match(helper, /const uniqueR2Files=new Map\(\)/);
  assert.match(helper, /if\(identity&&!uniqueR2Files\.has\(identity\)\)uniqueR2Files\.set\(identity,file\)/);
  assert.match(helper, /!response\.ok\|\|result\.deleted!==true/);
  assert.match(helper, /response\.status===404&&result\.reason===\"not_found\"/);
  assert.match(helper, /pendingImageKitDeletes=Array\.from\(uniqueR2Files\.values\(\)\)/);
});

test('changing a legacy parish image URL clears its stale fileId while preserving unchanged IDs', () => {
  const fieldHandler = html.slice(html.indexOf('panel.querySelectorAll("[data-life-field]")'), html.indexOf('const del=panel.querySelector("#life-admin-delete")'));
  assert.match(fieldHandler, /const previousValue=entry\[field\]/);
  assert.match(fieldHandler, /else if\(input\.value!==previousValue\)entry\.fileId=""/);
  assert.match(fieldHandler, /if\(Array\.isArray\(entry\.images\)\)entry\.fileId=entry\.images\[0\]\?\.fileId\|\|""/);
});

test('replacing parish voice notes and videos queues the old R2 objects for safe deletion', () => {
  assert.match(html, /entry\.voiceNote\?\.fileId&&entry\.voiceNote\.fileId!==uploaded\.fileId\)pendingImageKitDeletes\.push/);
  assert.match(html, /entry\.video\?\.fileId&&entry\.video\.fileId!==uploaded\.fileId\)pendingImageKitDeletes\.push/);
});

test('replacing an announcement voice note queues its old R2 object for safe deletion', () => {
  assert.match(html, /p\.announcements\[idx\]\.voiceNote\?\.fileId&&p\.announcements\[idx\]\.voiceNote\.fileId!==uploaded\.fileId\)pendingImageKitDeletes\.push/);
  const deletion = html.slice(html.indexOf('panel.querySelectorAll("[data-ann-delete]")'), html.indexOf('panel.querySelector("#announcement-admin-add")'));
  assert.match(deletion, /removed\?\.voiceNote\?\.fileId/);
});

test('safe-delete queue sends only migration R2 URLs and never deletes legacy ImageKit objects', () => {
  const helper = html.slice(html.indexOf('async function deleteUnreferencedImageKitFiles()'), html.indexOf('const prayerAdminLabels'));
  assert.match(helper, /new URL\(file\.url\|\|""\)\.hostname==="notre-dame-media-api-r2-migration\.notredamedusecours5\.workers\.dev"/);
  assert.doesNotMatch(helper, /imagekit\.io.*\/delete|imagekit\.io.*delete/);
});

test('removing a legacy single parish photo first converts it to the tracked images array', () => {
  const removal = html.slice(html.indexOf('panel.querySelectorAll("[data-life-image-delete]")'), html.indexOf('panel.querySelectorAll("[data-life-field]")'));
  assert.match(removal, /if\(!Array\.isArray\(entry\.images\)\)entry\.images=\(entry\.image\|\|entry\.photo\)/);
  assert.match(removal, /fileId:entry\.fileId\|\|""/);
  assert.match(removal, /entry\.fileId=entry\.images\[0\]\?\.fileId\|\|""/);
});

test('iOS announcement audio sends expiry date in the R2 contentDate field', () => {
  assert.match(iosUploader, /appendField\("contentDate",\s*expiryDate,\s*boundary:\s*boundary,\s*to:\s*&body\)/);
  assert.doesNotMatch(iosUploader, /appendField\("expiryDate"/);
});

test('R2 safe deletion scans every configured media-bearing Firestore collection and device subcollection', () => {
  assert.match(r2Worker, /ROOT_COLLECTIONS\s*=\s*\["siteContent",\s*"prayerRequests",\s*"users"\]/);
  assert.match(r2Worker, /USER_SUBCOLLECTIONS\s*=\s*\["devices"\]/);
  assert.match(r2Worker, /PERMANENT_MEDIA_SECTIONS\.has\(section\)/);
  assert.match(r2Worker, /if\s*\(await isReferenced\(key, token\)\)/);
  assert.match(r2Worker, /Could not complete the Firestore media-reference scan/);
});

test('R2 safe deletion requires verified priest identity and fails closed on Firestore scan errors', () => {
  assert.match(r2Worker, /user\.email !== PRIEST_EMAIL \|\| user\.emailVerified !== true \|\| user\.disabled === true/);
  assert.match(r2Worker, /if \(!response\.ok\) throw new Error\("Could not complete the Firestore media-reference scan/);
  assert.match(r2Worker, /await env\.MEDIA_BUCKET\.delete\(key\)/);
  assert.match(r2Worker, /if \(await isReferenced\(key, token\)\)/);
});
