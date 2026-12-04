import {test} from 'node:test';
import assert from 'node:assert/strict';
import {readFile,stat} from 'node:fs/promises';
import {catalog} from '../scripts/catalog-source.mjs';
import {permittedLicense,plainText,usableImage,photoMigration} from '../scripts/photo-metadata.mjs';
import {getPlacePhoto} from '../src/place-photos.mjs';
const photo={city_id:'madrid',name:'Barrio de las Letras',photo_url:'https://upload.wikimedia.org/example.jpg',photo_credit:'Autor · CC BY-SA 4.0',photo_license_url:'https://creativecommons.org/licenses/by-sa/4.0/',photo_source_url:'https://commons.wikimedia.org/wiki/File:Example.jpg',local_path:'places/madrid-0123456789ab.jpg'};
test('Respeta fotos propias y resuelve las del catálogo en GitHub Pages',()=>{
 const place={city_id:'madrid',name:photo.name,origin:'catalog',photo_url:null};
 const resolved=getPlacePhoto(place,'/Europa2027/',[photo]);assert.equal(resolved.src,'/Europa2027/places/madrid-0123456789ab.jpg');assert.equal(resolved.fallbackSrc,photo.photo_url);
 const custom=getPlacePhoto({...place,photo_url:'https://example.com/mi-foto.jpg',photo_credit:'Mi foto'},'./',[photo]);assert.equal(custom.src,'https://example.com/mi-foto.jpg');assert.equal(custom.credit,'Mi foto');assert.equal(custom.sourceUrl,undefined);
 assert.equal(getPlacePhoto({...place,origin:'manual'},'./',[photo]),null);
 assert.equal(getPlacePhoto({...place,name:'Lugar nuevo'},'./',[photo]),null);
 const unsafe=getPlacePhoto(place,'./',[{...photo,local_path:'../../secret.png'}]);assert.equal(unsafe.src,photo.photo_url);
});
test('Licencias y tipos excluyen material no reutilizable, mapas y logos',()=>{
 for(const label of ['CC BY 2.0','CC BY-SA 3.0','CC BY-SA 4.0','CC0','Public domain'])assert.ok(permittedLicense(label));
 for(const label of ['All rights reserved','CC BY-NC 4.0','CC BY-ND 4.0','GFDL',''])assert.ok(!permittedLicense(label));
 const page={title:'File:Street photo.jpg',imageinfo:[{mime:'image/jpeg',width:1200,height:800,extmetadata:{Artist:{value:'<a href="test">Autor &amp; colega</a>'},LicenseShortName:{value:'CC BY-SA 4.0'}}}]};
 assert.ok(usableImage(page));assert.ok(!usableImage({...page,title:'File:Madrid locator map.png'}));assert.ok(!usableImage({...page,imageinfo:[{...page.imageinfo[0],mime:'image/svg+xml'}]}));
 assert.equal(plainText('<a>Autor &amp; colega</a>'),'Autor & colega');
});
test('El SQL escapa apóstrofes y conserva fotos personalizadas ya cargadas',()=>{
 const sql=photoMigration([{...photo,name:"Campo de' Fiori",photo_credit:"L'autore"}]);assert.ok(sql.includes("Campo de'' Fiori"));assert.ok(sql.includes("L''autore"));assert.ok(sql.includes("p.origin='catalog'"));assert.ok(sql.includes("nullif(trim(p.photo_url),'') is null"));assert.ok(!sql.includes('delete from'));
});
test('Las 100 fotos están descargadas y tienen crédito, licencia y fuente',async()=>{
 const rows=JSON.parse(await readFile(new URL('../data/place-photos.json',import.meta.url),'utf8'));assert.equal(rows.length,100,'Faltan fotos: ejecutar npm.cmd run photos:fetch');
 for(const p of catalog){const row=rows.find(r=>r.city_id===p.city_id&&r.name===p.name);assert.ok(row,'Falta foto de '+p.name);assert.ok(row.photo_credit.length>5);assert.ok(permittedLicense(row.license));assert.ok(row.photo_source_url.startsWith('https://commons.wikimedia.org/'));assert.ok(/^https?:\/\//.test(row.photo_license_url));assert.ok(row.photo_url.startsWith('https://'));assert.ok(/^places\/[a-z]+-[0-9a-f]{12}\.(jpg|png|webp)$/.test(row.local_path));}
 const files=await Promise.all(rows.map(row=>stat(new URL('../public/'+row.local_path,import.meta.url))));assert.ok(files.every(file=>file.size>=1000&&file.size<=3*1024*1024));
});
