import test from 'node:test';
import assert from 'node:assert/strict';
import {stayDays,scheduleValues,activityDay,activitySortKey,upcomingActivity} from '../src/activity-schedule.mjs';
const trip={start_date:'2027-01-01',end_date:'2027-01-17'};
const stay={start_date:'2027-01-01',end_date:'2027-01-04'};
const base={day:'2027-01-03',duration:'90',cost:'',status:'Propuesta'};
test('Madrid permite llegada y excluye traslado del 4',()=>{
 assert.deepEqual(stayDays(stay,trip),['2027-01-01','2027-01-02','2027-01-03']);
 for(const day of ['2026-12-31','2027-01-04','2027-02-30',''])assert.throws(()=>scheduleValues({...base,day},stay,trip,'Europe/Madrid'));
});
test('día obligatorio y hora a definir sin inventar medianoche',()=>{
 const value=scheduleValues(base,stay,trip,'Europe/Madrid');
 assert.equal(value.planned_date,'2027-01-03');assert.equal(value.starts_at,null);assert.equal(value.cost_eur,null);
 assert.throws(()=>scheduleValues(base,undefined,trip,'Europe/Madrid'));
});
test('medianoche se convierte usando la ciudad, no el dispositivo',()=>{
 const value=scheduleValues({...base,day:'2027-01-01',hour:'00',minute:'15'},stay,trip,'Europe/Madrid');
 assert.equal(value.starts_at,'2026-12-31T23:15:00.000Z');
 assert.equal(activityDay({starts_at:value.starts_at},'Europe/Madrid'),'2027-01-01');
});
test('planes sin hora se ordenan después de los que tienen hora el mismo día',()=>{
 const dayOnly={planned_date:'2027-01-03',starts_at:null};
 assert.ok(activitySortKey(dayOnly,'Europe/Madrid')>activitySortKey({starts_at:'2027-01-03T08:00:00Z'},'Europe/Madrid'));
 assert.equal(upcomingActivity(dayOnly,'Europe/Madrid',Date.parse('2027-01-03T15:00:00Z')),true);
 assert.equal(upcomingActivity(dayOnly,'Europe/Madrid',Date.parse('2027-01-03T23:30:00Z')),false);
});
test('restringe a fechas globales del viaje y valida hora y costo',()=>{
 assert.deepEqual(stayDays({...stay,start_date:'2026-12-29'},trip),['2027-01-01','2027-01-02','2027-01-03']);
 for(const values of [{hour:'24'},{hour:'12',minute:'60'},{cost:'-1'},{duration:'0'}])assert.throws(()=>scheduleValues({...base,...values},stay,trip,'Europe/Madrid'));
});
