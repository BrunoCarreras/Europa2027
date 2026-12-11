import {readFile,writeFile} from 'node:fs/promises';
const names=['001_initial.sql','002_catalog.sql','003_hardening.sql','004_explicit_api_grants.sql','005_anonymous_invitations.sql','006_own_content_removal.sql','007_catalog_photos.sql','008_simple_transport.sql','009_logistics_removal.sql','010_profile_avatars.sql','011_shared_expenses.sql','012_activity_dates.sql'];
const parts=await Promise.all(names.map(async name=>{
 const text=await readFile(new URL('../supabase/migrations/'+name,import.meta.url),'utf8');
 return '\n-- ===== '+name+' =====\n'+text.replace(/^begin;\s*$/gm,'').replace(/^commit;\s*$/gm,'');
}));
await writeFile(new URL('../supabase/INSTALACION_COMPLETA.sql',import.meta.url),'-- EUROPA 2027: SOLO PARA UN PROYECTO NUEVO SIN MIGRACIONES APLICADAS.\n-- Una transaccion: estructura, catalogo, permisos y acceso anonimo por invitacion.\n-- No contiene tokens ni codigos predecibles. No crea usuarios ni concede plazas.\nbegin;\n'+parts.join('\n')+'\ncommit;\n');
console.log('Instalador actualizado con las doce migraciones.');
