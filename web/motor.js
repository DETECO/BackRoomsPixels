// Insertado en el precargador de Godot durante la exportación Web.
async function fetchGameFile(file) {
    const hashes = __GAME_HASHES__;
    if (!Object.prototype.hasOwnProperty.call(hashes, file)) return fetch(file);
    const hash = hashes[file];
    const url = new URL(file, document.baseURI);
    url.searchParams.set('v', hash);
    const download = () => fetch(url, { integrity: 'sha256-' + hash });
    if (file !== 'index.wasm' || !window.isSecureContext) return download();

    let cache;
    try {
        cache = await caches.open('BackRoomsPixels-motor-v1');
        const hit = await cache.match(url);
        if (hit) {
            const bytes = await hit.arrayBuffer();
            const digest = await crypto.subtle.digest('SHA-256', bytes);
            if (btoa(String.fromCharCode(...new Uint8Array(digest))) === hash) {
                return new Response(bytes, { headers: { 'Content-Type': 'application/wasm' } });
            }
            await cache.delete(url);
        }
    } catch {
        // Almacenamiento bloqueado o lectura fallida. No tocar los guardados.
        return download();
    }

    const response = await download();
    if (response.ok) {
        // No retrasar el inicio por la escritura o por falta de espacio.
        const copy = response.clone();
        (async () => {
            const previous = await cache.keys();
            await cache.put(url, copy);
            for (const request of previous) {
                const old = new URL(request.url);
                if (old.pathname === url.pathname && old.href !== url.href) {
                    await cache.delete(request);
                }
            }
        })().catch(() => {});
    }
    return response;
}
