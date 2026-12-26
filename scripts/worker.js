self.addEventListener('install', (event) => {
  event.waitUntil(caches.open(version).then((cache) => cache.addAll(resources)))
})
self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches
      .keys()
      .then((keys) =>
        Promise.all(
          keys
            .filter((k) => k.startsWith('bookshelf-') && k !== version)
            .map((k) => caches.delete(k)),
        ),
      )
      .then(() => self.clients.claim()),
  )
})
self.addEventListener('fetch', (event) => {
  const url = new URL(event.request.url)
  if (event.request.method !== 'GET' || url.origin !== self.location.origin) return
  const path = url.pathname === '/' ? '/index.html' : url.pathname
  if (path === '/runtime-config.js') {
    event.respondWith(
      caches.open(version).then(async (cache) => {
        try {
          const response = await fetch(event.request, { cache: 'no-store' })
          if (response.ok) await cache.put(path, response.clone())
          return response
        } catch {
          return (await cache.match(path)) || Response.error()
        }
      }),
    )
    return
  }
  if (!resources.includes(path)) return
  event.respondWith(
    caches.open(version).then(async (cache) => (await cache.match(path)) || fetch(event.request)),
  )
})
