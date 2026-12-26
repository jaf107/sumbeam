// Keeps the app's own files, so Sumbeam opens without internet. It never keeps anything about a person: only files from
// this address are looked at, and entries come from another one.

const KEPT = 'app-files';

// Built files carry a code in their name that changes with what is inside, such as main.dart.2933f666.js.
const neverChanges = (path) => /\.[0-9a-f]{8}(\.[a-z0-9]+)?$/.test(path);

const isOurs = (address) => new URL(address).origin === location.origin;

self.addEventListener('install', (event) => {
  self.skipWaiting();
  event.waitUntil(caches.open(KEPT).then((kept) => kept.add('./')));
});

self.addEventListener('activate', (event) => event.waitUntil(self.clients.claim()));

// The page tells which files it used. The ones of an older version can go.
self.addEventListener('message', (event) => event.waitUntil(keepOnly(event.data.filter(isOurs))));

async function keepOnly(used) {
  const kept = await caches.open(KEPT);
  const home = new URL('./', self.registration.scope).href;
  const wanted = new Set([home, ...used]);
  for (const request of await kept.keys()) {
    if (neverChanges(new URL(request.url).pathname) && !wanted.has(request.url)) await kept.delete(request);
  }
  for (const address of wanted) {
    if (await kept.match(address)) continue;
    const answer = await fetch(address);
    if (answer.ok) await kept.put(address, answer);
  }
}

self.addEventListener('fetch', (event) => {
  const { request } = event;
  if (request.method !== 'GET' || !isOurs(request.url)) return;
  const isPage = request.mode === 'navigate';
  event.respondWith(neverChanges(new URL(request.url).pathname) ? fromKept(request) : fromInternet(request, isPage));
});

async function fromKept(request) {
  const kept = await caches.open(KEPT);
  return (await kept.match(request)) ?? fetch(request);
}

// The newest version when there is internet, and otherwise the kept one.
async function fromInternet(request, isPage) {
  const kept = await caches.open(KEPT);
  // Every page of the app is the same file. The address may hold a sign-in code, so that is never kept.
  const name = isPage ? './' : request;
  try {
    const answer = await fetch(request);
    if (answer.ok && (isPage || (await kept.match(name)))) await kept.put(name, answer.clone());
    return answer;
  } catch (problem) {
    const old = await kept.match(name);
    if (old) return old;
    throw problem;
  }
}
