const http = require('http');
const fs = require('fs');
const path = require('path');

const port = process.env.PORT || 3000;
const dataFile = path.join(__dirname, 'data.json');
const publicRoot = path.resolve(__dirname);
const publicFiles = new Set([
  'index.html',
  'style.css',
  'script.js',
  'multas.js',
  'supabase-client.js',
  'cropped-WK.png',
  'Posto WK ao Entardecer.png'
]);

function emptyState() {
  return {
    entries: [],
    boletos: [],
    creditos: [],
    preenchimentoHeaders: [],
    preenchimentoRows: [],
    resumoVolumeRows: [],
    entryIdCounter: 1,
    activeFilters: { unidade: '', distribuidora: '', produto: '', motorista: '' },
    boletoFilters: { unidade: '', distribuidora: '', produto: '', motorista: '' }
  };
}

function readData() {
  try {
    if (!fs.existsSync(dataFile)) return emptyState();
    const data = JSON.parse(fs.readFileSync(dataFile, 'utf8'));
    return data && typeof data === 'object' && !Array.isArray(data) ? data : emptyState();
  } catch (error) {
    console.error('Não foi possível ler o estado salvo:', error.message);
    return emptyState();
  }
}

function writeData(data) {
  fs.writeFileSync(dataFile, JSON.stringify(data, null, 2));
}

function getPublicFilePath(requestUrl) {
  const pathname = new URL(requestUrl, 'http://localhost').pathname;
  const relativePath = pathname === '/' ? 'index.html' : pathname.slice(1);
  if (!publicFiles.has(relativePath)) return null;
  const filePath = path.resolve(publicRoot, relativePath);
  if (filePath !== publicRoot && !filePath.startsWith(`${publicRoot}${path.sep}`)) {
    return null;
  }
  return filePath;
}

function sendJson(res, statusCode, payload) {
  res.writeHead(statusCode, { 'Content-Type': 'application/json; charset=utf-8' });
  res.end(JSON.stringify(payload));
}

const server = http.createServer((req, res) => {
  const requestUrl = req.url || '/';
  const pathname = new URL(requestUrl, 'http://localhost').pathname;

  if (pathname === '/health') {
    sendJson(res, 200, { ok: true });
    return;
  }

  if (req.method === 'GET' && pathname === '/api/state') {
    sendJson(res, 200, readData());
    return;
  }

  if (req.method === 'POST' && pathname === '/api/state') {
    let body = '';
    req.on('data', chunk => body += chunk);
    req.on('end', () => {
      try {
        const data = JSON.parse(body || '{}');
        if (!data || typeof data !== 'object' || Array.isArray(data)) {
          throw new Error('O estado enviado deve ser um objeto JSON.');
        }
        writeData(data);
        sendJson(res, 200, { ok: true });
      } catch (error) {
        console.error('Não foi possível salvar o estado:', error.message);
        sendJson(res, 400, { ok: false, error: error.message });
      }
    });
    return;
  }

  const filePath = getPublicFilePath(requestUrl);
  if (filePath && fs.existsSync(filePath) && fs.statSync(filePath).isFile()) {
    const ext = path.extname(filePath).toLowerCase();
    const typeMap = {
      '.html': 'text/html; charset=utf-8',
      '.js': 'application/javascript; charset=utf-8',
      '.css': 'text/css; charset=utf-8',
      '.json': 'application/json; charset=utf-8'
    };
    res.writeHead(200, { 'Content-Type': typeMap[ext] || 'application/octet-stream' });
    res.end(fs.readFileSync(filePath));
    return;
  }

  res.writeHead(404, { 'Content-Type': 'text/plain; charset=utf-8' });
  res.end('Not found');
});

server.listen(port, () => {
  console.log(`Servidor rodando em http://localhost:${port}`);
});
