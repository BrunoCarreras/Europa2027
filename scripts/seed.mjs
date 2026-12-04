import {writeFile,mkdir} from 'node:fs/promises';
import {catalog} from './catalog-source.mjs';
const trip='20270000-0000-4000-8000-000000000001';
await mkdir('data',{recursive:true});
await writeFile('data/catalog.json',JSON.stringify(catalog,null,2)+'\n');
const literal=s=>"'"+s.replaceAll("'","''")+"'";
const rows=catalog.map(p=>'('+[trip,p.city_id,p.name,p.category,p.description,p.source_url,'catalog'].map(literal).join(',')+')');
await writeFile('supabase/migrations/002_catalog.sql',`-- 100 lugares iniciales. Tarifas, horarios y coordenadas sin verificar: NULL.\n-- Referencias generales por ciudad; revisión individual pendiente.\nbegin;\ninsert into public.places(trip_id,city_id,name,category,description,source_url,origin) values\n${rows.join(',\n')}\non conflict (trip_id,city_id,lower(name)) where origin='catalog' do nothing;\n-- No presentar la importación técnica del catálogo como movimientos del grupo.\ndelete from public.movements where actor_id is null and action='agregó un lugar';\ncommit;\n`);
console.log(`Catálogo generado: ${catalog.length} lugares, 20 por ciudad.`);
