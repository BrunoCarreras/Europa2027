import {test} from 'node:test';
import assert from 'node:assert/strict';
import {canRemoveOwnContent,visibleContent} from '../src/content.mjs';
import {budget} from '../src/logic.mjs';
test('Solo se ofrece eliminar contenido propio; el rol owner no cambia la autoria',()=>{
 const own={created_by:'perfil-a',origin:'manual'},other={created_by:'perfil-b',origin:'manual',role:'owner'};
 assert.ok(canRemoveOwnContent('place',own,'perfil-a'));
 assert.ok(canRemoveOwnContent('activity',own,'perfil-a'));
 assert.ok(!canRemoveOwnContent('place',other,'perfil-a'));
 assert.ok(!canRemoveOwnContent('activity',other,'perfil-a'));
 assert.ok(!canRemoveOwnContent('place',{created_by:null,origin:'catalog'},'perfil-a'));
 assert.ok(!canRemoveOwnContent('place',{created_by:'perfil-a',origin:'catalog'},'perfil-a'));
 assert.ok(!canRemoveOwnContent('activity',own,''));
 assert.ok(canRemoveOwnContent('comment',{user_id:'perfil-a'},'perfil-a'));
 assert.ok(!canRemoveOwnContent('comment',{user_id:'perfil-b'},'perfil-a'));
});
test('Perfil recuperado conserva el derecho sobre su contenido sin usar la identidad Auth del nuevo celular',()=>{
 const place={created_by:'perfil-estable',origin:'manual'};
 assert.ok(canRemoveOwnContent('place',place,'perfil-estable'));
 assert.ok(!canRemoveOwnContent('place',place,'auth-nuevo-dispositivo'));
 assert.ok(!canRemoveOwnContent('place',{...place,deleted_at:'2026-12-04'},'perfil-estable'));
});
test('Retirar una propuesta la quita de coincidencias y estimados, conservando los datos originales',()=>{
 const activities=[{id:'a',cost_eur:20,status:'Propuesta',deleted_at:'2026-12-04'},{id:'b',cost_eur:30,status:'Propuesta'}],comments=[{id:'c',activity_id:'a',user_id:'otro',body:'Conservar'},{id:'d',activity_id:'b'},{id:'e',activity_id:'b',deleted_at:'2026-12-04'}],parts=[{activity_id:'a',user_id:'yo',status:'Confirmado'},{activity_id:'b',user_id:'yo',status:'Me interesa'}];
 const result=visibleContent([{id:'p',deleted_at:'2026-12-04'},{id:'q'}],activities,comments,parts);
 assert.deepEqual(result.activities.map(a=>a.id),['b']);assert.deepEqual(result.places.map(p=>p.id),['q']);assert.deepEqual(result.comments.map(c=>c.id),['d']);
 assert.equal(budget(result.activities,result.participations,'yo').estimated,30);
 assert.equal(comments[0].body,'Conservar');assert.equal(comments.length,3);assert.equal(parts.length,2);
 const restored=visibleContent([],activities.map(a=>({...a,deleted_at:null})),comments,parts);
 assert.equal(restored.participations.length,2);assert.ok(restored.comments.some(c=>c.id==='c'));
});

test('Reservas: solo el perfil autor puede borrar, tambien despues de recuperar sesion',()=>{const own={created_by:'perfil-estable'},other={created_by:'otro',role:'owner'};assert.equal(canRemoveOwnContent('logistics',own,'perfil-estable'),true);assert.equal(canRemoveOwnContent('logistics',own,'auth-nuevo'),false);assert.equal(canRemoveOwnContent('logistics',other,'perfil-estable'),false);assert.equal(canRemoveOwnContent('logistics',{created_by:null},'perfil-estable'),false);assert.equal(canRemoveOwnContent('logistics',{...own,deleted_at:'2026-12-04'},'perfil-estable'),false);});
