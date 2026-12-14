import { defineConfig } from 'vite';
import basicSsl from '@vitejs/plugin-basic-ssl';

// WebXR requires a secure context. On localhost plain HTTP is fine, but a headset
// on your LAN needs HTTPS — run `npm run dev` with VR_HTTPS=1 to get a self-signed cert.
export default defineConfig({
  base: './',
  plugins: process.env.VR_HTTPS ? [basicSsl()] : [],
  server: { host: true },
});
