import { spawn } from 'bun';
import { watch } from 'node:fs';
import path from 'node:path';

const root = import.meta.dir;
const buildDir = path.join(root, 'build');
const port = Number(process.env.PORT) || 5173;

const vite = spawn({
  cmd: ['bunx', 'vite', 'build', '--watch', '--mode', 'development'],
  cwd: root,
  stdout: 'inherit',
  stderr: 'inherit',
});

const reloadClients = new Set();

function broadcastReload() {
  for (const controller of reloadClients) {
    try {
      controller.enqueue(`data: reload\n\n`);
    } catch {
      reloadClients.delete(controller);
    }
  }
}

const RELOAD_SNIPPET = `<script>
(() => {
  const es = new EventSource('/__reload');
  es.onmessage = () => location.reload();
  es.onerror = () => { es.close(); setTimeout(() => location.reload(), 500); };
})();
</script>`;

const server = Bun.serve({
  port,
  async fetch(req) {
    const url = new URL(req.url);

    if (url.pathname === '/__reload') {
      let controller;
      const stream = new ReadableStream({
        start(c) {
          controller = c;
          reloadClients.add(c);
          c.enqueue(`: connected\n\n`);
        },
        cancel() {
          reloadClients.delete(controller);
        },
      });
      return new Response(stream, {
        headers: {
          'Content-Type': 'text/event-stream',
          'Cache-Control': 'no-cache, no-transform',
          'Connection': 'keep-alive',
        },
      });
    }

    const pathname = url.pathname === '/' ? '/index.html' : url.pathname;
    const filePath = path.join(buildDir, decodeURIComponent(pathname));

    if (!filePath.startsWith(buildDir)) {
      return new Response('Forbidden', { status: 403 });
    }

    const file = Bun.file(filePath);
    if (!(await file.exists())) {
      return new Response('Not Found', { status: 404 });
    }

    if (pathname === '/index.html') {
      const html = await file.text();
      const injected = html.includes('</body>')
        ? html.replace('</body>', `${RELOAD_SNIPPET}</body>`)
        : html + RELOAD_SNIPPET;
      return new Response(injected, {
        headers: { 'Content-Type': 'text/html; charset=utf-8', 'Cache-Control': 'no-cache' },
      });
    }

    return new Response(file, { headers: { 'Cache-Control': 'no-cache' } });
  },
});

let debounce;
watch(buildDir, { recursive: true }, () => {
  clearTimeout(debounce);
  debounce = setTimeout(broadcastReload, 120);
});

console.log(`\n  ➜  UI dev server   http://localhost:${server.port}`);
console.log(`     Watch + reload   enabled`);
console.log(`     FiveM build dir  ${buildDir}\n`);

function shutdown() {
  try { vite.kill(); } catch {}
  try { server.stop(); } catch {}
  process.exit(0);
}
process.on('SIGINT', shutdown);
process.on('SIGTERM', shutdown);
