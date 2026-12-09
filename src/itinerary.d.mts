export type ItineraryFilters={city?:string;creator?:string;query?:string};
export function matchesItinerary(entry:{city_id:string;created_by?:string|null;title:string},filters?:ItineraryFilters):boolean;
