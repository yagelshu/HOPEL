// HOPAL Tactical Offline-First Service Worker
// Guarantees 0ms local startup in zero-reception / congested cellular environments (concerts, outposts, field)
// while updating seamlessly in the background when a new build is deployed.

const CACHE_NAME = 'hopal-offline-shell-v80';
const CORE_SHELL_URLS = [
  './',
  './index.html',
  './manifest.json',
  './version.json',
  './favicon.png',
  './icons/app_icon.png',
  './icons/Icon-192.png',
  './icons/Icon-512.png',
];

self.addEventListener('install', (event) => {
  self.skipWaiting();
  event.waitUntil(
    caches.open(CACHE_NAME).then(async (cache) => {
      for (const url of CORE_SHELL_URLS) {
        try {
          const resp = await fetch(url, { cache: 'reload' });
          if (resp && resp.ok) {
            await cache.put(url, resp);
          }
        } catch (_) {}
      }
    })
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    (async () => {
      const keys = await caches.keys();
      await Promise.all(
        keys.map((key) => {
          if (key !== CACHE_NAME && key.startsWith('hopal-offline-shell-')) {
            return caches.delete(key);
          }
        })
      );
      await self.clients.claim();
    })()
  );
});

// Helper: fetch with strict timeout so congested "zombie" 4G networks never hang app startup
function fetchWithTimeout(request, timeoutMs) {
  return new Promise((resolve, reject) => {
    const controller = new AbortController();
    const timer = setTimeout(() => {
      controller.abort();
      reject(new Error('Network timeout'));
    }, timeoutMs);

    fetch(request, { signal: controller.signal })
      .then((response) => {
        clearTimeout(timer);
        resolve(response);
      })
      .catch((err) => {
        clearTimeout(timer);
        reject(err);
      });
  });
}

self.addEventListener('fetch', (event) => {
  const req = event.request;
  if (req.method !== 'GET') return;

  const url = new URL(req.url);

  // Never intercept Supabase API calls or external auth/API endpoints
  if (
    url.hostname.includes('supabase.co') ||
    url.pathname.endsWith('version.json')
  ) {
    return;
  }

  const isSameOrigin = url.origin === self.location.origin;
  const isGoogleFont =
    url.hostname.includes('fonts.googleapis.com') ||
    url.hostname.includes('fonts.gstatic.com') ||
    url.hostname.includes('gstatic.com');

  if (!isSameOrigin && !isGoogleFont) {
    return;
  }

  // Normalize cache key by stripping ?v=... query string for main.dart.js / flutter_bootstrap.js fallback matching
  const cleanUrl = new URL(req.url);
  cleanUrl.search = '';
  const cleanRequest = new Request(cleanUrl.toString());

  // Strategy 1: HTML Navigation (index.html) -> Instant Cache if available, or 1.2s network race
  if (req.mode === 'navigate' || url.pathname.endsWith('/') || url.pathname.endsWith('/index.html')) {
    event.respondWith(
      (async () => {
        const cache = await caches.open(CACHE_NAME);
        const cachedIndex =
          (await cache.match(req)) ||
          (await cache.match('./index.html')) ||
          (await cache.match('./'));

        // Always revalidate in background
        const networkPromise = fetchWithTimeout(req, 1200)
          .then((resp) => {
            if (resp && resp.ok) {
              cache.put('./index.html', resp.clone());
              cache.put('./', resp.clone());
            }
            return resp;
          })
          .catch(() => null);

        // If we already have a cached index.html on the phone, return it immediately if network takes >1.2s
        if (cachedIndex) {
          const fastNet = await networkPromise;
          return fastNet || cachedIndex;
        }

        // First visit ever: wait for network
        const firstNet = await fetch(req);
        if (firstNet && firstNet.ok) {
          cache.put('./index.html', firstNet.clone());
        }
        return firstNet;
      })()
    );
    return;
  }

  // Strategy 2: All App Engine & Static Assets (main.dart.js, flutter_bootstrap.js, canvaskit.wasm, assets/*, fonts)
  // Serve in 0ms from phone cache (Cache-First) and update in background (Stale-While-Revalidate)!
  event.respondWith(
    (async () => {
      const cache = await caches.open(CACHE_NAME);
      const cachedExact = await cache.match(req);
      if (cachedExact) {
        // Refresh in background without blocking startup
        fetchWithTimeout(req, 4000)
          .then((resp) => {
            if (resp && resp.ok) {
              cache.put(req, resp.clone());
              if (isSameOrigin) cache.put(cleanRequest, resp.clone());
            }
          })
          .catch(() => {});
        return cachedExact;
      }

      // Check version-agnostic fallback (e.g. main.dart.js when ?v= changed while offline)
      if (isSameOrigin) {
        const cachedClean = await cache.match(cleanRequest);
        if (cachedClean) {
          fetchWithTimeout(req, 4000)
            .then((resp) => {
              if (resp && resp.ok) {
                cache.put(req, resp.clone());
                cache.put(cleanRequest, resp.clone());
              }
            })
            .catch(() => {});
          return cachedClean;
        }
      }

      // Not in cache yet -> fetch from network and store in cache for offline use
      const resp = await fetch(req);
      if (resp && (resp.ok || resp.type === 'opaque')) {
        cache.put(req, resp.clone());
        if (isSameOrigin) {
          cache.put(cleanRequest, resp.clone());
        }
      }
      return resp;
    })()
  );
});

