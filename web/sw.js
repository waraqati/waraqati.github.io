// يحفظ ملفات التطبيق في الجهاز، فيفتح سريعاً وبلا إنترنت.
// الصفحة وملف البدء من الشبكة أولاً، فيصل كل تحديث عند توفر الإنترنت.
'use strict';
const CACHE = 'waraqati-app-1';
const HASHED = /\.[0-9a-f]{8}\.\w+$/;
const WAIT = 5000;
// محرك الرسم من خادم Google. رقم إصداره في عنوانه، فالمحفوظ صحيح دائماً.
const ENGINE = 'https://www.gstatic.com/flutter-canvaskit/';

self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (event) => event.waitUntil((async () => {
  for (const name of await caches.keys()) {
    if (name.startsWith('waraqati-app-') && name !== CACHE) {
      await caches.delete(name);
    }
  }
  await self.clients.claim();
})()));

self.addEventListener('fetch', (event) => {
  const request = event.request;
  const url = new URL(request.url);
  if (request.method === 'GET' && request.url.startsWith(ENGINE)) {
    event.respondWith(saved(event));
    return;
  }
  if (request.method !== 'GET' || url.origin !== self.location.origin ||
      request.headers.has('range')) return;
  if (url.pathname.endsWith('/version.json') ||
      url.pathname.endsWith('/sw.js') ||
      // ملف التطبيق ينزل من الشبكة، ولا يُحفظ مكان الصفحة الرئيسية.
      url.pathname.endsWith('.apk')) return;
  event.respondWith(HASHED.test(url.pathname) ? saved(event) : fresh(event));
});

async function keep(request, reply) {
  if (!reply.ok || !['basic', 'cors'].includes(reply.type)) return;
  try {
    const cache = await caches.open(CACHE);
    await cache.put(request, reply);
    // نسخة واحدة من ملف التطبيق الكبير.
    const path = new URL(request.url).pathname;
    if (/\/main\.dart\.[0-9a-f]{8}\.js$/.test(path)) {
      for (const old of await cache.keys()) {
        const other = new URL(old.url).pathname;
        if (other !== path && /\/main\.dart\.[0-9a-f]{8}\.js$/.test(other)) {
          await cache.delete(old);
        }
      }
    }
    if (request.url.startsWith(ENGINE)) {
      const version = request.url.slice(0, ENGINE.length + 40);
      for (const old of await cache.keys()) {
        if (old.url.startsWith(ENGINE) && !old.url.startsWith(version)) {
          await cache.delete(old);
        }
      }
    }
  } catch (error) {
    // مساحة ممتلئة: يعمل التطبيق من الشبكة كالمعتاد.
  }
}

// اسم الملف يتغير مع محتواه، فالمحفوظ صحيح دائماً.
async function saved(event) {
  const hit = await (await caches.open(CACHE)).match(event.request);
  if (hit) return hit;
  const reply = await fetch(event.request);
  event.waitUntil(keep(event.request, reply.clone()));
  return reply;
}

async function fresh(event) {
  const cache = await caches.open(CACHE);
  const key = event.request.mode === 'navigate'
    ? new Request(new URL('./', self.registration.scope))
    : event.request;
  const hit = await cache.match(key);
  const network = fetch(event.request).then((reply) => {
    event.waitUntil(keep(key, reply.clone()));
    return reply;
  });
  if (!hit) return network;
  event.waitUntil(network.catch(() => {}));
  const late = new Promise((done) => setTimeout(() => done(hit), WAIT));
  return Promise.race([network.catch(() => hit), late]);
}
