import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';
import { VitePWA } from 'vite-plugin-pwa';
export default defineConfig({base:'./',plugins:[react(),VitePWA({registerType:'prompt',includeAssets:['icon.svg','icon-192.png','icon-512.png'],manifest:{name:'Europa 2027',short_name:'Europa',lang:'es',start_url:'.',display:'standalone',background_color:'#f7f6f2',theme_color:'#244e46',icons:[{src:'icon-192.png',sizes:'192x192',type:'image/png'},{src:'icon-512.png',sizes:'512x512',type:'image/png'},{src:'icon.svg',sizes:'any',type:'image/svg+xml',purpose:'any'}]},workbox:{navigateFallback:'index.html',globPatterns:['**/*.{js,css,html,svg,png}'],globIgnores:['**/places/**']}})]});
