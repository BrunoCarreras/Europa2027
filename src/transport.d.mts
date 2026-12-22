import type {Logistics} from './types';
export type Stop={name:string;city:string;city_id:string;timezone:string;kind:string;aliases:string};
export const transportStops:Stop[];
export function stopSuggestions(query:string,kind:string):Stop[];
export function findStop(name:string,kind:string):Stop|undefined;
export type LogisticsInput={company?:string;kind:string;title:string;city_id:string;departure_name:string;arrival_name:string;starts_at:string;ends_at:string;start_timezone:string;end_timezone:string;traveler_ids:string[];address:string;notes:string;reservation:string};
export function logisticsValues(input:LogisticsInput,previous?:Logistics|null):Omit<Logistics,'id'|'trip_id'>;
