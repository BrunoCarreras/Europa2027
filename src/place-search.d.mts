import type {Place} from './types';
export type TouristPlace=Pick<Place,'name'|'city_id'|'category'|'description'|'source_url'|'latitude'|'longitude'>&{file?:string;photo_url?:string;photo_credit?:string;photo_license_url?:string;photo_source_url?:string};
export const centers:Record<string,number[]>;
export function nearCity(city:string,lat:number,lon:number):boolean;
export function suggestCategory(text:string):string;
export function searchTouristPlaces(query:string,city:string,cityName:string,signal:AbortSignal):Promise<TouristPlace[]>;
export function completeTouristPhoto(place:TouristPlace,signal:AbortSignal):Promise<TouristPlace>;
