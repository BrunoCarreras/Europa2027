import {normalize,toUtc} from './logic.mjs';
const point=(name,city,city_id,timezone,kind,aliases='')=>({name,city,city_id,timezone,kind,aliases});
export const transportStops=[
point('Madrid Puerta de Atocha - Almudena Grandes','Madrid','madrid','Europe/Madrid','Tren','atocha atucha atu'),
point('Madrid Chamartín - Clara Campoamor','Madrid','madrid','Europe/Madrid','Tren'),
point('Barcelona Sants','Barcelona','barcelona','Europe/Madrid','Tren'),
point('Paris Gare de Lyon','París','paris','Europe/Paris','Tren'),
point('Paris Gare du Nord','París','paris','Europe/Paris','Tren'),
point('Paris Montparnasse','París','paris','Europe/Paris','Tren'),
point('Roma Termini','Roma','roma','Europe/Rome','Tren'),
point('Roma Tiburtina','Roma','roma','Europe/Rome','Tren'),
point('Firenze Santa Maria Novella','Florencia','florencia','Europe/Rome','Tren','florencia smn'),
point('Madrid Barajas (MAD)','Madrid','madrid','Europe/Madrid','Vuelo'),
point('Barcelona El Prat (BCN)','Barcelona','barcelona','Europe/Madrid','Vuelo'),
point('París Orly (ORY)','París','paris','Europe/Paris','Vuelo'),
point('París Charles de Gaulle (CDG)','París','paris','Europe/Paris','Vuelo','roissy'),
point('París Beauvais (BVA)','París','paris','Europe/Paris','Vuelo'),
point('Roma Fiumicino (FCO)','Roma','roma','Europe/Rome','Vuelo','leonardo da vinci'),
point('Roma Ciampino (CIA)','Roma','roma','Europe/Rome','Vuelo'),
point('Florencia Peretola (FLR)','Florencia','florencia','Europe/Rome','Vuelo'),
point('Buenos Aires Ezeiza (EZE)','Buenos Aires','madrid','America/Argentina/Buenos_Aires','Vuelo','ministro pistarini'),
point('Buenos Aires Aeroparque (AEP)','Buenos Aires','madrid','America/Argentina/Buenos_Aires','Vuelo','jorge newbery')];
export function stopSuggestions(query,kind){const q=normalize(query.trim());if(q.length<2)return [];return transportStops.filter(s=>s.kind===kind&&normalize(s.name+' '+s.city+' '+s.aliases).includes(q)).slice(0,5);}
export function findStop(name,kind){return transportStops.find(s=>s.kind===kind&&normalize(s.name)===normalize(name.trim()));}
export function logisticsValues(f,previous=null){
 const start=toUtc(f.starts_at,f.start_timezone),end=toUtc(f.ends_at,f.end_timezone);if(!start)throw Error('Agregá la fecha y hora de salida.');if(end&&Date.parse(end)<Date.parse(start))throw Error('La llegada debe ser posterior a la salida.');
 const stay=f.kind==='Alojamiento',from=f.departure_name.trim(),to=f.arrival_name.trim();if(!stay&&(!from||!to))throw Error('Completá origen y destino.');
 const origin=findStop(from,f.kind),destination=findStop(to,f.kind),route=(origin?.city||from)+' → '+(destination?.city||to);
 return {kind:f.kind,title:f.title.trim()||(stay?from:route),city_id:f.city_id,departure_name:from||null,arrival_name:stay?null:to,starts_at:start,start_timezone:f.start_timezone,ends_at:end,end_timezone:f.end_timezone,traveler_ids:f.traveler_ids,company:(f.company===undefined?previous?.company:f.company.trim())||null,address:stay?(f.address.trim()||null):previous?.address||null,notes:f.notes.trim()||null,reservation:f.reservation.trim()||null,latitude:previous?.latitude??null,longitude:previous?.longitude??null};
}
