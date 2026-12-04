import {normalize} from './logic.mjs';
import {plainText,usableImage} from '../scripts/photo-metadata.mjs';
export const centers={madrid:[40.4168,-3.7038],barcelona:[41.3874,2.1686],paris:[48.8566,2.3522],roma:[41.9028,12.4964],florencia:[43.7696,11.2558]};
export function nearCity(city,lat,lon){const c=centers[city];if(!c||!Number.isFinite(lat)||!Number.isFinite(lon))return false;const rad=Math.PI/180;const dlat=(lat-c[0])*rad,dlon=(lon-c[1])*rad;const a=Math.sin(dlat/2)**2+Math.cos(c[0]*rad)*Math.cos(lat*rad)*Math.sin(dlon/2)**2;return 6371*2*Math.atan2(Math.sqrt(a),Math.sqrt(1-a))<65;}
export function suggestCategory(text){const n=normalize(text);return /museo|galeria|pinacoteca/.test(n)?'Museos':/estadio|deport|futbol/.test(n)?'Deportes':/parque|jardin/.test(n)?'Parques':/mercado|comercial/.test(n)?'Compras':/restaurante|gastronom|tapas/.test(n)?'Gastronomía':/basilica|catedral|iglesia|templo|palacio|torre|monumento|fuente|plaza|puente|anfiteatro/.test(n)?'Monumentos':'Otros';}
async function api(host,params,signal){const url=new URL('https://'+host+'/w/api.php');url.search=new URLSearchParams({action:'query',format:'json',formatversion:'2',origin:'*',...params});const response=await fetch(url,{signal:AbortSignal.any([signal,AbortSignal.timeout(12000)]),credentials:'omit',referrerPolicy:'no-referrer'});if(!response.ok)throw Error('No se pudo consultar la búsqueda.');const data=await response.json();if(data.error)throw Error('La búsqueda no está disponible ahora.');return data.query?.pages||[];}
export async function searchTouristPlaces(query,city,cityName,signal){
 const pages=await api('es.wikipedia.org',{generator:'search',gsrsearch:query+' '+cityName,gsrnamespace:'0',gsrlimit:'8',prop:'extracts|coordinates|pageimages|info',exintro:'1',explaintext:'1',exsentences:'2',exlimit:'max',colimit:'max',coprimary:'primary',piprop:'name',pilicense:'free',pilimit:'max',inprop:'url'},signal);
 return pages.sort((a,b)=>(a.index||0)-(b.index||0)).filter(p=>normalize(p.title)!==normalize(cityName)&&p.extract&&nearCity(city,p.coordinates?.[0]?.lat,p.coordinates?.[0]?.lon)).slice(0,5).map(p=>({name:p.title,city_id:city,category:suggestCategory(p.title+' '+p.extract),description:p.extract.slice(0,1200),source_url:p.fullurl||'https://es.wikipedia.org/?curid='+p.pageid,latitude:p.coordinates[0].lat,longitude:p.coordinates[0].lon,file:p.pageimage}));
}
export async function completeTouristPhoto(place,signal){
 if(!place.file)return place;
 const pages=await api('commons.wikimedia.org',{titles:'File:'+place.file,prop:'imageinfo',iiprop:'url|size|mime|extmetadata',iiurlwidth:'960',iiextmetadatalanguage:'en'},signal);
 const image=pages.find(usableImage)?.imageinfo[0];if(!image)return place;
 const m=image.extmetadata;return {...place,photo_url:image.thumburl||image.url,photo_credit:plainText(m.Attribution?.value||m.Artist.value)+' · '+plainText(m.LicenseShortName.value),photo_license_url:m.LicenseUrl?.value||image.descriptionurl,photo_source_url:image.descriptionurl};
}
