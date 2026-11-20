import assert from 'node:assert/strict';
import { test, before, after } from 'node:test';
import { readFile } from 'node:fs/promises';
import { pathToFileURL, fileURLToPath } from 'node:url';
import path from 'node:path';
const runtime=process.env.PGLITE_RUNTIME??fileURLToPath(new URL('../node_modules/@electric-sql/pglite',import.meta.url));
const {PGlite}=await import(pathToFileURL(path.join(runtime,'dist/index.js')));
const {btree_gist}=await import(pathToFileURL(path.join(runtime,'dist/contrib/btree_gist.js')));
const db=new PGlite({extensions:{btree_gist}});
const id=n=>`00000000-0000-0000-0000-${String(n).padStart(12,'0')}`;
const M=id(1),A=id(2),B=id(3),H=id(4),HS=id(5),N=id(6),O=id(7),D=id(8),C1=id(9),C2=id(10);
const scalar=async(q,p=[])=>Object.values((await db.query(q,p)).rows[0])[0];
before(async()=>{
 await db.exec(await readFile(new URL('./fixture.sql',import.meta.url),'utf8'));
 await db.exec(`ALTER TABLE iglesia ADD COLUMN tipo text DEFAULT 'HIJA',
 ADD COLUMN iglesia_padre_id uuid REFERENCES iglesia(id),ADD COLUMN activo boolean DEFAULT true,
 ADD COLUMN fecha_eliminacion timestamptz;
 CREATE OR REPLACE FUNCTION fn_es_pastor_en(p uuid) RETURNS boolean LANGUAGE sql STABLE AS $$
 SELECT p=nullif(current_setting('test.pastor',true),'')::uuid $$;
 CREATE OR REPLACE FUNCTION fn_es_operativo_en(p uuid) RETURNS boolean LANGUAGE sql STABLE AS $$
 SELECT p=nullif(current_setting('test.operativo',true),'')::uuid $$;`);
 await db.exec(await readFile(new URL('../sql/10_grupo_administrativo.propuesta.sql',import.meta.url),'utf8'));
 for(const [i,n,t,p,a] of [[M,'Madre','HIJA',null,true],[A,'Sat A','SATELITE',M,true],
 [B,'Sat B','SATELITE',M,true],[H,'Hija autónoma','HIJA',M,true],[HS,'Sat de la hija','SATELITE',H,true],
 [N,'Sat anidado','SATELITE',A,true],[O,'Sat sin padre','SATELITE',null,true],
 [D,'Sat inactivo','SATELITE',M,false],[C1,'Ciclo1','SATELITE',null,true],[C2,'Ciclo2','SATELITE',C1,true]]) {
 await db.query('INSERT INTO iglesia(id,nombre,tipo,iglesia_padre_id,activo) VALUES($1,$2,$3,$4,$5)',[i,n,t,p,a]);
 }
 await db.query('UPDATE iglesia SET iglesia_padre_id=$1 WHERE id=$2',[C2,C1]);
});
after(()=>db.close());
test('madre y todos sus satélites comparten grupo sin fusionar IDs',async()=>{
 for(const i of [M,A,B,N])assert.equal(await scalar('SELECT private.fn_grupo_administrativo_vigente($1)',[i]),M);
 assert.equal(await scalar('SELECT private.fn_son_del_mismo_grupo($1,$2)',[A,B]),true);
 assert.equal(await scalar('SELECT count(*) FROM iglesia'),10);
});
test('una hija autónoma corta la cadena aunque tenga madre registrada',async()=>{
 assert.equal(await scalar('SELECT private.fn_grupo_administrativo_vigente($1)',[H]),H);
 assert.equal(await scalar('SELECT private.fn_grupo_administrativo_vigente($1)',[HS]),H);
 assert.equal(await scalar('SELECT private.fn_son_del_mismo_grupo($1,$2)',[M,H]),false);
 assert.equal(await scalar('SELECT private.fn_son_del_mismo_grupo($1,$2)',[A,HS]),false);
});
test('sedes inválidas, inactivas, ciclos y satélite huérfano no abren acceso',async()=>{
 for(const i of [null,id(999),O,D,C1,C2])assert.equal(await scalar('SELECT private.fn_grupo_administrativo_vigente($1)',[i]),null);
 assert.equal(await scalar('SELECT private.fn_son_del_mismo_grupo($1,$2)',[null,null]),false);
});
test('autoridad de la madre administra sus satélites, no una hija autónoma',async()=>{
 await db.query("SELECT set_config('test.actor',$1,false),set_config('test.rol','miembro',false),set_config('test.pastor',$2,false)",[id(90),M]);
 for(const i of [M,A,B,N])assert.equal(await scalar('SELECT private.fn_puede_administrar_sede_grupo($1)',[i]),true);
 assert.equal(await scalar('SELECT private.fn_puede_administrar_sede_grupo($1)',[H]),false);
});
test('pastor local no obtiene por herencia administración de madre ni satélite hermano',async()=>{
 await db.query("SELECT set_config('test.pastor',$1,false)",[A]);
 assert.equal(await scalar('SELECT private.fn_puede_administrar_sede_grupo($1)',[A]),true);
 assert.equal(await scalar('SELECT private.fn_puede_administrar_sede_grupo($1)',[M]),false);
 assert.equal(await scalar('SELECT private.fn_puede_administrar_sede_grupo($1)',[B]),false);
});
test('miembro común y anónimo no administran aunque pertenezcan al grupo',async()=>{
 await db.query("SELECT set_config('test.pastor','',false),set_config('test.operativo','',false)");
 assert.equal(await scalar('SELECT private.fn_puede_administrar_sede_grupo($1)',[A]),false);
 await db.query("SELECT set_config('test.actor','',false),set_config('test.rol','admin',false)");
 assert.equal(await scalar('SELECT private.fn_puede_administrar_sede_grupo($1)',[A]),false);
});
