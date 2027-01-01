import { createApp } from './app.js';

const port = Number(process.env.PORT || 8787);
const { server } = createApp({
  dataDir: process.env.DATA_DIR || './data',
  trustProxy: process.env.TRUST_PROXY === '1',
  corsOrigin: process.env.CORS_ORIGIN || '',
  webDir: new URL('../web', import.meta.url).pathname,
  contactEmail: process.env.CONTACT_EMAIL || '',
});
server.listen(port, () => console.log(`mam server listening on ${port}`));
for (const sig of ['SIGTERM', 'SIGINT']) process.on(sig, () => server.close(() => process.exit(0)));
