import type {Place} from './types';
export type PhotoRecord={city_id:string;name:string;photo_url:string;photo_credit:string;photo_license_url:string;photo_source_url:string;local_path:string;license:string;author:string;file_title:string;article:string;checked_at:string;bytes:number};
export const catalogPhotoRows:PhotoRecord[];
export function getPlacePhoto(place:Pick<Place,'name'|'city_id'|'origin'|'photo_url'|'photo_credit'|'photo_license_url'|'photo_source_url'>,base?:string,rows?:PhotoRecord[]):{src:string;fallbackSrc:string|undefined;credit:string;licenseUrl:string|undefined;sourceUrl:string|undefined}|null;
