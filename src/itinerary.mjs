import {normalize} from './logic.mjs';
export function matchesItinerary(entry,{city='',creator='',query=''}={}){return (!city||entry.city_id===city)&&(!creator||entry.created_by===creator)&&(!query.trim()||normalize(entry.title||'').includes(normalize(query.trim())));}
