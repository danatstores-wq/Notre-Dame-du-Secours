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
  let handler;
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
    document: { addEventListener(type, callback) { if (type === 'click') handler = callback; } },
    window: { ReactNativeWebView: { postMessage(message) { sent.push(JSON.parse(message)); } } },
    navigator: {},
    setTimeout,
    URL,
    File,
    Blob,
    console,
  };
  vm.runInNewContext('(' + getParishMediaClickHandler() + ')', context);
  assert.equal(typeof handler, 'function', 'click handler registered');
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

test('Android native bridge accepts bundled-site messages and routes both video actions', () => {
  assert.match(app, /!webViewReady\.current\s*\|\|\s*\(Platform\.OS !== 'android' && !isTrustedParishUrl\(messageSource\)\)/);
  assert.match(app, /message\.type === 'DOWNLOAD_PARISH_VIDEO' \|\| message\.type === 'SHARE_PARISH_VIDEO'/);
  assert.match(app, /message\.type === 'DOWNLOAD_PARISH_VIDEO' \? 'download' : 'share'/);
  assert.match(app, /handleParishVideo\(message\.url, message\.type === 'DOWNLOAD_PARISH_VIDEO' \? 'download' : 'share'\)/);
});

test('native video handler validates the URL, downloads a non-empty file, and checks HTTP status', () => {
  assert.match(app, /parsed\.protocol !== 'https:'/);
  assert.match(app, /imagekit\\\.io/);
  assert.match(app, /FileSystem\.downloadAsync\(url, fileUri\)/);
  assert.match(app, /download\.status < 200 \|\| download\.status >= 300/);
  assert.match(app, /FileSystem\.getInfoAsync\(download\.uri\)/);
  assert.match(app, /!fileInfo\.exists \|\| !fileInfo\.size/);
});

test('native video share and gallery-save paths call their platform APIs', () => {
  assert.match(app, /Sharing\.isAvailableAsync\(\)/);
  assert.match(app, /Sharing\.shareAsync\(download\.uri/);
  assert.match(app, /MediaLibrary\.requestPermissionsAsync\(false, \['video'\]\)/);
  assert.match(app, /MediaLibrary\.createAssetAsync\(download\.uri\)/);
});
