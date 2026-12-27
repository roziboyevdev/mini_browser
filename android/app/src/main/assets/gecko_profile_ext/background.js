'use strict';

let activeProfile = null;
let registeredScript = null;

function formatBrandList(brands, useFullVersion) {
  if (!Array.isArray(brands) || brands.length === 0) return null;
  return brands
    .map((b) => {
      const ver = useFullVersion ? b.fullVersion : b.majorVersion;
      return `"${b.brand}";v="${ver}"`;
    })
    .join(', ');
}

/**
 * Injected synchronously at document_start into the page's main JS world via
 * Gecko's Xray wrappers (`wrappedJSObject` + `exportFunction` + `cloneInto`)
 * so CSP is never triggered and `window` gains zero extra own properties.
 */
function pagePatchScript(profile) {
  try {
    if (!profile) return;
    const pageWin = window.wrappedJSObject || window;
    const navProto = pageWin.Navigator && pageWin.Navigator.prototype;
    if (!navProto) return;

    const defineNavGetter = (prop, valueFn) => {
      try {
        pageWin.Object.defineProperty(
          navProto,
          prop,
          cloneInto(
            {
              configurable: true,
              enumerable: true,
              get: exportFunction(valueFn, pageWin),
            },
            pageWin,
            { cloneFunctions: true }
          )
        );
      } catch (_) {}
    };

    if (profile.userAgent) {
      defineNavGetter('userAgent', () => profile.userAgent);
    }
    if (profile.vendor !== undefined && profile.vendor !== null) {
      defineNavGetter('vendor', () => profile.vendor);
    }
    if (profile.platform) {
      defineNavGetter('platform', () => profile.platform);
    }
    defineNavGetter('webdriver', () => false);

    if (profile.clientHints) {
      const ch = profile.clientHints;
      const lowEntropyBrands = (ch.brands || []).map((b) => ({
        brand: String(b.brand),
        version: String(b.majorVersion),
      }));
      const fullVersionList = (ch.brands || []).map((b) => ({
        brand: String(b.brand),
        version: String(b.fullVersion),
      }));

      const makeUaData = () => {
        const obj = new pageWin.Object();
        obj.brands = cloneInto(lowEntropyBrands, pageWin);
        obj.mobile = Boolean(ch.mobile);
        obj.platform = String(ch.platform || 'Android');
        obj.getHighEntropyValues = exportFunction((hints) => {
          const requested = Array.isArray(hints) ? hints : [];
          const result = {
            brands: lowEntropyBrands,
            mobile: Boolean(ch.mobile),
            platform: String(ch.platform || 'Android'),
          };
          for (const key of requested) {
            if (key === 'platformVersion') result.platformVersion = String(ch.platformVersion || '');
            else if (key === 'model') result.model = String(ch.model || '');
            else if (key === 'uaFullVersion') result.uaFullVersion = String(ch.fullVersion || '');
            else if (key === 'fullVersionList') result.fullVersionList = fullVersionList;
            else if (key === 'architecture') result.architecture = '';
            else if (key === 'bitness') result.bitness = '';
            else if (key === 'wow64') result.wow64 = false;
            else if (key === 'formFactors') result.formFactors = [ch.mobile ? 'Mobile' : 'Desktop'];
          }
          return pageWin.Promise.resolve(cloneInto(result, pageWin));
        }, pageWin);
        obj.toJSON = exportFunction(
          () =>
            cloneInto(
              {
                brands: lowEntropyBrands,
                mobile: Boolean(ch.mobile),
                platform: String(ch.platform || 'Android'),
              },
              pageWin
            ),
          pageWin
        );
        return obj;
      };

      let cachedUaData = null;
      defineNavGetter('userAgentData', () => {
        if (!cachedUaData) cachedUaData = makeUaData();
        return cachedUaData;
      });
    } else {
      // Non-Chromium engines (Gecko/WebKit) do not expose navigator.userAgentData.
      try {
        if ('userAgentData' in navProto) {
          delete navProto.userAgentData;
        }
      } catch (_) {}
    }
  } catch (_) {}
}

async function syncContentScript(profile) {
  if (registeredScript) {
    try {
      await registeredScript.unregister();
    } catch (_) {}
    registeredScript = null;
  }
  if (!profile) return;
  try {
    const code = `(${pagePatchScript.toString()})(${JSON.stringify(profile)});`;
    registeredScript = await browser.contentScripts.register({
      matches: ['<all_urls>'],
      allFrames: true,
      matchAboutBlank: true,
      runAt: 'document_start',
      js: [{ code }],
    });
  } catch (_) {}
}

function setHeader(headers, name, value) {
  const lower = name.toLowerCase();
  const filtered = headers.filter((h) => h.name.toLowerCase() !== lower);
  if (value !== null && value !== undefined) {
    filtered.push({ name, value });
  }
  return filtered;
}

browser.webRequest.onBeforeSendHeaders.addListener(
  (details) => {
    let headers = details.requestHeaders || [];
    // Never leak X-Requested-With.
    headers = setHeader(headers, 'X-Requested-With', null);

    if (activeProfile) {
      if (activeProfile.userAgent) {
        headers = setHeader(headers, 'User-Agent', activeProfile.userAgent);
      }
      if (activeProfile.clientHints) {
        const ch = activeProfile.clientHints;
        const secChUa = formatBrandList(ch.brands, false);
        const fullList = formatBrandList(ch.brands, true);
        if (secChUa) headers = setHeader(headers, 'Sec-CH-UA', secChUa);
        headers = setHeader(headers, 'Sec-CH-UA-Mobile', ch.mobile ? '?1' : '?0');
        headers = setHeader(headers, 'Sec-CH-UA-Platform', `"${ch.platform}"`);
        if (ch.platformVersion) {
          headers = setHeader(headers, 'Sec-CH-UA-Platform-Version', `"${ch.platformVersion}"`);
        }
        if (ch.model !== undefined && ch.model !== null) {
          headers = setHeader(headers, 'Sec-CH-UA-Model', `"${ch.model}"`);
        }
        if (fullList) {
          headers = setHeader(headers, 'Sec-CH-UA-Full-Version-List', fullList);
        }
      }
    }

    return { requestHeaders: headers };
  },
  { urls: ['<all_urls>'] },
  ['blocking', 'requestHeaders']
);

const port = browser.runtime.connectNative('mini_browser_profile');
port.onMessage.addListener(async (msg) => {
  if (!msg || msg.type !== 'setProfile') return;
  activeProfile = msg.profile || null;
  await syncContentScript(activeProfile);
  try {
    port.postMessage({ type: 'ack', requestId: msg.requestId || 0 });
  } catch (_) {}
});
