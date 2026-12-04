import {useEffect,useState} from 'react';
import {getPlacePhoto,catalogPhotoRows} from './place-photos.mjs';
import type {Place} from './types';
export default function PlacePhoto({place,detail=false}:{place:Place;detail?:boolean}){
 const photo=getPlacePhoto(place,import.meta.env.BASE_URL),[attempt,setAttempt]=useState(0);
 useEffect(()=>setAttempt(0),[photo?.src,photo?.fallbackSrc]);
 if(!photo)return null;
 const source=attempt===0?photo.src:attempt===1?photo.fallbackSrc:undefined;
 if(!source)return null;
 const img=<img className={detail?undefined:'place-photo'} src={source} alt={place.name} loading={detail?'eager':'lazy'} decoding="async" referrerPolicy="no-referrer" onError={()=>setAttempt(n=>n+1)}/>;
 return detail?<figure className="place-figure">{img}<figcaption>{photo.credit}{photo.sourceUrl&&<> · <a href={photo.sourceUrl} target="_blank" rel="noreferrer">Original y autor</a></>}{photo.licenseUrl&&<> · <a href={photo.licenseUrl} target="_blank" rel="noreferrer">Licencia / permiso</a></>} · Recorte para presentación.</figcaption></figure>:img;
}
export function PlacePhotoCredits(){
 const photos=catalogPhotoRows;
 if(!photos.length)return null;
 return <><h3>Fotografías de los lugares</h3><p>Fotos de Wikimedia Commons, con recorte visual para las tarjetas. Cada original conserva su licencia.</p>{photos.map(p=><div className="photo-credit" key={p.city_id+'|'+p.name}><strong>{p.name}</strong><p>{p.author}</p><a href={p.photo_source_url} target="_blank" rel="noreferrer">Original</a> · <a href={p.photo_license_url} target="_blank" rel="noreferrer">{p.license}</a></div>)}</>;
}
