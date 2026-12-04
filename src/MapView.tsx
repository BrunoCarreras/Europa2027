import {useEffect,useRef} from 'react';
import L from 'leaflet';
import 'leaflet/dist/leaflet.css';
import type {Activity,Logistics,Place} from './types';
export default function MapView({places,activities,logistics,onPlace}:{places:Place[];activities:Activity[];logistics:Logistics[];onPlace:(p:Place)=>void}){
 const el=useRef<HTMLDivElement>(null);
 useEffect(()=>{if(!el.current)return;const map=L.map(el.current,{scrollWheelZoom:false}).setView([43,5],4);L.tileLayer('https://tile.openstreetmap.org/{z}/{x}/{y}.png',{maxZoom:19,attribution:'© <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a>'}).addTo(map);const bounds:L.LatLngExpression[]=[];
 const marker=(lat:number,lng:number,label:string,color:string,click?:()=>void)=>{const point:[number,number]=[lat,lng];bounds.push(point);const m=L.circleMarker(point,{radius:9,color:'#fff',weight:2,fillColor:color,fillOpacity:1}).addTo(map);const text=document.createElement('span');text.textContent=label;m.bindTooltip(text);if(click)m.on('click',click);};
 places.filter(p=>p.latitude!==null&&p.longitude!==null).forEach(p=>{const a=activities.find(a=>a.place_id===p.id&&a.status!=='Cancelada');marker(p.latitude!,p.longitude!,p.name,a?.status==='Confirmada'?'#244e46':a?'#c07143':'#8c91a1',()=>onPlace(p));});
 logistics.filter(l=>l.kind==='Alojamiento'&&l.latitude!==null&&l.longitude!==null).forEach(l=>marker(l.latitude!,l.longitude!,l.title,'#715594'));
 if(bounds.length)map.fitBounds(L.latLngBounds(bounds),{padding:[35,35],maxZoom:14});const observer=new ResizeObserver(()=>map.invalidateSize());observer.observe(el.current);return()=>{observer.disconnect();map.remove();};
 },[places,activities,logistics,onPlace]);
 return <><div className="map" ref={el} aria-label="Mapa de lugares y alojamientos"/><p className="hint">Gris: catálogo · Terracota: propuestas · Verde: confirmadas · Violeta: alojamiento. Solo se muestran ubicaciones con coordenadas cargadas.</p></>;
}
