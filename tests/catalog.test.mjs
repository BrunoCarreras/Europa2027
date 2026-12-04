import {test} from 'node:test';
import assert from 'node:assert/strict';
import {readFile} from 'node:fs/promises';
import {catalog} from '../scripts/catalog-source.mjs';
import {normalize} from '../src/logic.mjs';
test('Catálogo de 100 lugares en cinco ciudades, sin duplicados por ciudad',()=>{assert.equal(catalog.length,100);for(const city of ['madrid','barcelona','paris','roma','florencia'])assert.equal(catalog.filter(p=>p.city_id===city).length,20);assert.equal(new Set(catalog.map(p=>p.city_id+normalize(p.name))).size,100);assert.ok(catalog.some(p=>p.name.includes('David de Miguel Ángel')));});
test('La copia de vista previa coincide con los datos de importación',async()=>{assert.deepEqual(JSON.parse(await readFile(new URL('../data/catalog.json',import.meta.url),'utf8')),catalog);for(const p of catalog){assert.ok(p.description.length>20);assert.ok(p.source_url.startsWith('https://'));assert.equal(p.price_eur,undefined);assert.equal(p.verified_at,undefined);}});
