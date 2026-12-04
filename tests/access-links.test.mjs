import {test} from 'node:test';
import assert from 'node:assert/strict';
import {invitationFromHash,invitationUrl,normalizeRecoveryCode,validRecoveryCode} from '../src/access-links.mjs';
test('La invitación vive en el fragmento y conserva el subdirectorio de GitHub Pages',()=>{
 const token='a'.repeat(64),link=invitationUrl('https://brunocarreras.github.io/Europa2027/?old=value#old',token),u=new URL(link);
 assert.equal(u.pathname,'/Europa2027/');assert.equal(u.search,'');assert.equal(invitationFromHash(u.hash),token);
 assert.ok(!u.origin.includes(token));assert.ok(!u.pathname.includes(token));
});
test('No se aceptan nombres o fragmentos arbitrarios como credenciales de invitación',()=>{
 for(const value of ['#Bruno','#invite=Bruno','#invite=','', '#invite='+('a'.repeat(63))])assert.equal(invitationFromHash(value),null);
 assert.throws(()=>invitationUrl('javascript:alert(1)','a'.repeat(64)));
 assert.throws(()=>invitationUrl('https://example.com','Bruno'));
});
test('Recuperación admite formato copiado pero no un nombre o un código corto',()=>{
 const code='AABBCCDD-00112233-44556677-8899AABB-CCDDEEFF';
 assert.ok(validRecoveryCode(code));assert.ok(validRecoveryCode(' '+code+'\n'));assert.equal(normalizeRecoveryCode(code),'aabbccdd00112233445566778899aabbccddeeff');
 for(const invalid of ['Bruno','123456','a'.repeat(39),'g'.repeat(40)])assert.equal(validRecoveryCode(invalid),false);
});
