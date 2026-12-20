import {readFile} from 'node:fs/promises';
import {extname,resolve,sep} from 'node:path';
import {fileURLToPath} from 'node:url';

const root = fileURLToPath(new URL('../build/web/', import.meta.url));
const types = {
  '.html':'text/html', '.js':'text/javascript', '.mjs':'text/javascript',
  '.json':'application/json', '.wasm':'application/wasm', '.png':'image/png',
  '.css':'text/css', '.ttf':'font/ttf', '.otf':'font/otf', '.svg':'image/svg+xml',
};
export async function serveWeb(req,res) {
  try {
    const path=decodeURIComponent(new URL(req.url,'http://localhost').pathname);
    const file=resolve(root,path==='/'?'index.html':path.slice(1));
    if (!file.startsWith(resolve(root)+sep) || !['GET','HEAD'].includes(req.method)) {
      return res.writeHead(403).end();
    }
    const bytes=await readFile(file);
    res.writeHead(200,{'Content-Type':types[extname(file)]??'application/octet-stream',
      'Cache-Control':'no-store'}).end(bytes);
  } catch {
    res.writeHead(404).end();
  }
}
