export function plainText(value=''){
 return value.replace(/<[^>]*>/g,' ').replace(/&#(x[0-9a-f]+|[0-9]+);/gi,(_,n)=>{const cp=n[0].toLowerCase()==='x'?parseInt(n.slice(1),16):Number(n);return cp>0&&cp<=0x10ffff?String.fromCodePoint(cp):'';}).replace(/&(amp|quot|apos|nbsp|lt|gt);/g,(_,key)=>({amp:'&',quot:'"',apos:"'",nbsp:' ',lt:'<',gt:'>'}[key])).replace(/\s+/g,' ').trim();
}
export function permittedLicense(label){return /^(CC BY(?:-SA)? [1-4]\.\d(?: [A-Z]+)?|CC0(?: 1\.0)?|Public domain|PD-[\w-]+)$/i.test(label.trim());}
export function usableImage(page){
 const image=page.imageinfo?.[0],meta=image?.extmetadata;
 if(!image||!meta||!['image/jpeg','image/png','image/webp','image/tiff'].includes(image.mime))return false;
 if(/\b(map|locator|logo|flag|diagram|floorplan|coat of arms)\b/i.test(page.title))return false;
 return image.width>=600&&image.height>=400&&permittedLicense(plainText(meta.LicenseShortName?.value||''))&&!!plainText(meta.Artist?.value||meta.Attribution?.value||'');
}
export function photoMigration(rows){
 const quote=value=>"'"+String(value).replaceAll("'","''")+"'";
 const values=rows.map(r=>'('+[r.city_id,r.name,r.photo_url,r.photo_credit,r.photo_license_url,r.photo_source_url].map(quote).join(',')+')');
 return `-- Fotos de lugares: generadas desde metadatos de Wikimedia Commons.\n-- Actualizacion incremental. No volver a ejecutar el instalador completo.\nbegin;\nalter table public.places add column if not exists photo_source_url text;\ngrant update(photo_source_url) on public.places to authenticated;\n`+(values.length?`\nupdate public.places p set photo_url=v.url,photo_credit=v.credit,photo_license_url=v.license,photo_source_url=v.source\nfrom (values\n${values.join(',\n')}\n) as v(city_id,name,url,credit,license,source)\nwhere p.city_id=v.city_id and p.name=v.name and p.origin='catalog' and p.deleted_at is null\n  and nullif(trim(p.photo_url),'') is null;\n`:'-- Todavia no se descargaron fotos verificadas.\n')+`\nnotify pgrst,'reload schema';\ncommit;\n`;
}
