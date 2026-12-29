import { readFileSync } from 'node:fs';
import { createServer, request } from 'node:http';
import { isIPv4 } from 'node:net';
import { networkInterfaces } from 'node:os';
import { join } from 'node:path';

const project = process.argv[2];
const { address, port } = JSON.parse(readFileSync(join(project, 'table/network.json'), 'utf8'));
if (!isIPv4(address) || address.startsWith('127.') ||
    !Object.values(networkInterfaces()).flat().some(entry => entry?.address === address) ||
    !Number.isInteger(port) || port < 1024 || port > 65535) {
  throw new Error('El mando no tiene una dirección LAN válida. Vuelve a abrir el lanzador.');
}
const page = readFileSync(join(project, 'table/mobile.html'));
const hostHeader = `${address}:${port}`;
const maxControlBytes = 8192;

function reply(res, code, body, contentType = 'application/json; charset=utf-8') {
  res.writeHead(code, { 'Content-Type': contentType, 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff' });
  res.end(body);
}

const server = createServer((req, res) => {
  const fullUrl = req.url ?? '/';
  const route = fullUrl.split('?')[0];
  if (req.headers.host !== hostHeader || (req.headers.origin && req.headers.origin !== `http://${hostHeader}`)) {
    return reply(res, 403, '{"error":"Origen no autorizado"}');
  }
  if (req.method === 'GET' && route === '/') {
    return reply(res, 200, readFileSync(join(project, 'table/mobile.html')), 'text/html; charset=utf-8');
  }
  if (req.method === 'GET' && route === '/manifest.json') {
    return reply(res, 200, readFileSync(join(project, 'table/manifest.json')), 'application/manifest+json; charset=utf-8');
  }
  const isAssetGet = req.method === 'GET' && (
    /^\/api\/dm\/review\/(app|list|frame|(thumb|original|annotated|after)\/[a-f0-9]{32})$/.test(fullUrl) ||
    ['/health', '/dm-mobile', '/dm', '/dm-manifest.json', '/api/dm/state', '/api/travel/state'].includes(route) ||
    route === '/view' ||
    /^\/assets\/portrait\/[a-z0-9_-]+\.png$/i.test(route) ||
    /^\/assets\/icon\/[a-z0-9_-]+\.svg$/i.test(route)
  );
  const isJsonPost = req.method === 'POST' && (['/control', '/api/dm/command', '/api/travel/dm'].includes(route) ||
    /^\/api\/dm\/review\/(save|approve|reopen|visit)\/[a-f0-9]{32}$/.test(fullUrl));
  if (!isAssetGet && !isJsonPost) {
    return reply(res, 404, '{"error":"Ruta desconocida"}');
  }

  const length = Number(req.headers['content-length'] ?? 0);
  if (!Number.isSafeInteger(length) || length < 0 || length > maxControlBytes ||
      (isJsonPost && (!length || !req.headers['content-type']?.startsWith('application/json')))) {
    return reply(res, 400, '{"error":"Solicitud no válida"}');
  }

  const upstream = request({
    host: '127.0.0.1', port, path: fullUrl, method: req.method, agent: false,
    headers: {
      Host: hostHeader,
      'Content-Length': length,
      ...(req.headers.origin ? { Origin: req.headers.origin } : {}),
      ...(req.headers.authorization && route.startsWith('/api/dm/') ? { Authorization: req.headers.authorization } : {}),
      ...(length ? { 'Content-Type': 'application/json' } : {}),
    },
  }, response => {
    const outHeaders = {
      'Content-Type': response.headers['content-type'] ?? 'application/json; charset=utf-8',
      'Cache-Control': response.headers['cache-control'] ?? 'no-store',
      'X-Content-Type-Options': 'nosniff',
    };
    if (response.headers['content-length']) outHeaders['Content-Length'] = response.headers['content-length'];
    res.writeHead(response.statusCode ?? 502, outHeaders);
    response.on('error', () => res.destroy());
    response.pipe(res);
  });
  upstream.setTimeout(5000, () => upstream.destroy(new Error('Godot ocupado')));
  upstream.on('error', () => {
    if (!res.headersSent) reply(res, 503, '{"error":"Godot está preparando la mesa. Vuelve a intentarlo."}');
    else res.destroy();
  });
  res.on('close', () => { if (!res.writableEnded) upstream.destroy(); });
  req.pipe(upstream);
});

server.on('error', error => {
  console.error(`No se puede abrir el mando en ${hostHeader}: ${error.message}`);
  process.exitCode = 1;
});
server.listen(port, address, () => console.log(`Mando Stormwreck: http://${hostHeader}/`));
