import photoRows from '../data/place-photos.json' with {type:'json'};
import {safeUrl} from './logic.mjs';
export const catalogPhotoRows=photoRows;
export function getPlacePhoto(place,base='./',rows=photoRows){
 const custom=safeUrl(place.photo_url),curated=place.origin==='catalog'?rows.find(r=>r.city_id===place.city_id&&r.name===place.name):null;
 if(custom&&(!curated||safeUrl(curated.photo_url)!==custom))return {src:custom,fallbackSrc:undefined,credit:place.photo_credit||'Foto incorporada por el grupo',licenseUrl:safeUrl(place.photo_license_url),sourceUrl:curated?undefined:safeUrl(place.photo_source_url)};
 if(curated){
  const remote=safeUrl(curated.photo_url),local=/^places\/[a-z]+-[0-9a-f]{12}\.(jpg|png|webp)$/.test(curated.local_path)?base.replace(/\/?$/,'/')+curated.local_path:undefined;
  if(local||remote)return {src:local||remote,fallbackSrc:local?remote:undefined,credit:curated.photo_credit,licenseUrl:safeUrl(curated.photo_license_url),sourceUrl:safeUrl(curated.photo_source_url)};
 }
 return null;
}
