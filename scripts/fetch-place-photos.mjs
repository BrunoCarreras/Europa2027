// Descargar fotos publicas sin claves, IA, dependencias ni escrituras remotas.
import {mkdir,readFile,writeFile,stat} from 'node:fs/promises';
import {createHash} from 'node:crypto';
import {fileURLToPath} from 'node:url';
import targets from '../data/photo-targets.json' with {type:'json'};
import {plainText,usableImage,photoMigration} from './photo-metadata.mjs';
const root=new URL('../',import.meta.url),manifestUrl=new URL('data/place-photos.json',root),failedUrl=new URL('data/photo-pending.json',root);
const userAgent='Europa2027/1.0 (travel-photo-import; https://github.com/BrunoCarreras/Europa2027)';
const headers={'User-Agent':userAgent,'Accept':'application/json'};
const pause=ms=>new Promise(resolve=>setTimeout(resolve,ms));
const key=r=>r.city_id+'|'+r.name;
const saved=new Map(JSON.parse(await readFile(manifestUrl,'utf8')).map(r=>[key(r),r]));
const failures=[];
async function request(url,accept='application/json'){
 for(let attempt=0;attempt<3;attempt++){
  try{
   const r=await fetch(url,{headers:{...headers,Accept:accept},signal:AbortSignal.timeout(25000)});
   if([429,503,502,504].includes(r.status)){await pause(Math.min(30000,Number(r.headers.get('retry-after')||2)*1000*(attempt+1)));continue;}
   if(!r.ok)throw new Error('HTTP '+r.status);
   return r;
  }catch(e){if(attempt===2)throw e;await pause(1500*(attempt+1));}
 }
 throw new Error('Servicio ocupado; reintentá más tarde.');
}
async function api(host,params){
 const url=new URL('/w/api.php','https://'+host);url.search=new URLSearchParams({action:'query',format:'json',formatversion:'2',maxlag:'5',...params}).toString();
 const data=await(await request(url)).json();if(data.error)throw new Error(data.error.info||data.error.code);await pause(400);return data;
}
async function articleFiles(cityTargets){
 const data=await api('en.wikipedia.org',{titles:cityTargets.map(t=>t.article).join('|'),redirects:'1',prop:'pageimages',piprop:'name',pilicense:'free'});
 const aliases=new Map([...(data.query.normalized||[]),...(data.query.redirects||[])].map(n=>[n.from,n.to]));
 const pages=new Map(data.query.pages.map(p=>[p.title,p]));
 return new Map(cityTargets.map(t=>{let title=t.article;for(let n=0;n<5&&aliases.has(title);n++)title=aliases.get(title);return [key(t),pages.get(title)?.pageimage];}));
}
const infoParams={prop:'imageinfo',iiprop:'url|size|mime|extmetadata',iiurlwidth:'960',iiextmetadatalanguage:'en'};
async function candidates(target,file){
 const pages=[];
 file=target.file||file;
 if(file){const data=await api('commons.wikimedia.org',{...infoParams,titles:'File:'+file});pages.push(...(data.query?.pages||[]).filter(usableImage));}
 // Si la portada no tiene licencia/atribucion util, buscar una alternativa exacta.
 if(!pages.length&&!target.file){const data=await api('commons.wikimedia.org',{...infoParams,generator:'search',gsrnamespace:'6',gsrlimit:'8',gsrsearch:target.search+' filetype:bitmap'});pages.push(...(data.query?.pages||[]).sort((a,b)=>(a.index||0)-(b.index||0)).filter(usableImage));}
 return pages;
}
async function materialize(target,page){
 const image=page.imageinfo[0],meta=image.extmetadata,url=image.thumburl||image.url;
 if(!/^https:\/\/[^/]*wikimedia\.org\//.test(url))throw new Error('Origen de imagen inesperado');
 const response=await request(url,'image/*'),type=response.headers.get('content-type')?.split(';')[0],extension={'image/jpeg':'jpg','image/png':'png','image/webp':'webp'}[type];
 if(!extension)throw new Error('La respuesta no es una foto compatible');
 const bytes=Buffer.from(await response.arrayBuffer());if(bytes.length<1000||bytes.length>3*1024*1024)throw new Error('Tamaño de foto fuera de rango');
 const path='places/'+target.city_id+'-'+createHash('sha256').update(key(target)).digest('hex').slice(0,12)+'.'+extension;
 await writeFile(new URL('public/'+path,root),bytes);
 const license=plainText(meta.LicenseShortName.value),author=plainText(meta.Attribution?.value||meta.Artist.value),source=image.descriptionurl;
 return {city_id:target.city_id,name:target.name,photo_url:url,photo_credit:author+' · '+license,photo_license_url:meta.LicenseUrl?.value||source,photo_source_url:source,local_path:path,license,author,file_title:page.title,article:'https://en.wikipedia.org/wiki/'+encodeURIComponent(target.article.replaceAll(' ','_')),checked_at:new Date().toISOString().slice(0,10),bytes:bytes.length};
}
async function persist(){
 const rows=targets.map(t=>saved.get(key(t))).filter(Boolean);
 await writeFile(manifestUrl,JSON.stringify(rows,null,2)+'\n');
 await writeFile(new URL('supabase/migrations/007_catalog_photos.sql',root),photoMigration(rows));
 const safe=s=>s.replaceAll('|','/').replaceAll('\n',' ');
 await writeFile(new URL('FOTOS_LUGARES.md',root),'# Fotos de lugares\n\nFotos descargadas de Wikimedia Commons. Se redimensionan/recortan visualmente con CSS. Cada original conserva su licencia.\n\n| Ciudad | Lugar | Autor | Licencia | Fuente |\n| --- | --- | --- | --- | --- |\n'+rows.map(r=>`| ${r.city_id} | ${safe(r.name)} | ${safe(r.author)} | [${safe(r.license)}](${r.photo_license_url}) | [Original](${r.photo_source_url}) |`).join('\n')+'\n');
}
await mkdir(new URL('public/places/',root),{recursive:true});
for(const city of [...new Set(targets.map(t=>t.city_id))]){
 const cityTargets=targets.filter(t=>t.city_id===city),needed=[];
 for(const t of cityTargets){const cached=saved.get(key(t));const normalize=s=>s.replaceAll('_',' ').normalize('NFC');if(cached&&(!t.file||normalize(cached.file_title)===normalize('File:'+t.file))&&!process.argv.includes('--refresh')){try{if((await stat(new URL('public/'+cached.local_path,root))).size>=1000)continue;}catch{}}needed.push(t);}
 if(!needed.length){console.log(city+': fotos ya descargadas.');continue;}
 console.log('\nBuscando fotos de '+city+'…');
 let files;
 try{files=await articleFiles(needed);}catch(e){console.error('No se pudo consultar Wikipedia: '+(e.cause?.code||e.message));console.error('No se cambió ninguna credencial ni dato de Supabase.');process.exitCode=1;break;}
 for(const target of needed){
  try{
   const pages=await candidates(target,files.get(key(target)));let chosen,lastError;
   for(const page of pages.slice(0,4)){try{chosen=await materialize(target,page);break;}catch(e){lastError=e;}}
   if(!chosen)throw lastError||new Error('Sin fotografía con licencia y crédito verificables');
   saved.set(key(target),chosen);await persist();console.log('✓ '+target.name+' ('+chosen.license+')');
  }catch(e){failures.push({...target,error:e.message});console.log('Pendiente: '+target.name+' — '+e.message);}
  await pause(500);
 }
}
await persist();await writeFile(failedUrl,JSON.stringify(failures,null,2)+'\n');
console.log('\nFotos disponibles: '+saved.size+' / '+targets.length+'.');
console.log('Archivos preparados: '+fileURLToPath(manifestUrl)+' y 007_catalog_photos.sql.');
if(saved.size!==targets.length||failures.length){process.exitCode=1;console.log('Podés repetir el comando: conserva las fotos que ya descargó.');}
