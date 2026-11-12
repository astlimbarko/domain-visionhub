import assert from 'node:assert/strict';
import { test } from 'node:test';
import { readFile } from 'node:fs/promises';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';
const require=createRequire(import.meta.url);
const ts=require(fileURLToPath(new URL('../../../frontend/node_modules/typescript/lib/typescript.js',import.meta.url)));
const compile=source=>ts.transpileModule(source,{compilerOptions:{module:ts.ModuleKind.ESNext,target:ts.ScriptTarget.ES2023}}).outputText;
const data=js=>'data:text/javascript;base64,'+Buffer.from(js).toString('base64');
const calendario=data(compile(await readFile(new URL('../../../frontend/src/utils/calendario-fechas.ts',import.meta.url),'utf8')));
const fuente=compile(await readFile(new URL('../../../frontend/src/utils/reporte-semanal.ts',import.meta.url),'utf8'))
 .replace(/from ['"]\.\/calendario-fechas['"]/,`from '${calendario}'`);
const {seleccionarConflictosSemana,conflictoSemanaBloqueante,mensajeConflictoSemana,esErrorConflictoSemana}=await import(data(fuente));
const r=(id,fecha,mega=null,noRealizada=false)=>({id,fecha_reunion:fecha,evento_megafiesta_id:mega,reunion_no_realizada:noRealizada});
test('jueves, viernes y domingo comparten la semana de celebración',()=>{
 const registros=[r('jueves','2026-11-05'),r('viernes','2026-11-06'),r('domingo','2026-11-08'),r('lunes','2026-11-09')];
 assert.deepEqual(seleccionarConflictosSemana(registros,'2026-11-02').map(x=>x.id),['jueves','viernes','domingo']);
});
test('lunes siguiente inicia otra semana',()=>assert.equal(seleccionarConflictosSemana([r('r','2026-11-08')],'2026-11-09').length,0));
test('megafiesta y reunión ordinaria de una casa son la misma ocupación semanal',()=>{
 assert.equal(seleccionarConflictosSemana([r('mega','2026-11-06','evento')],'2026-11-05').length,1);
});
test('marca no realizada también impide segundo reporte',()=>assert.equal(seleccionarConflictosSemana([r('no','2026-11-06',null,true)],'2026-11-05').length,1));
test('se excluyen el propio reporte editado y la marca que se sustituye',()=>{
 const registros=[r('propio','2026-11-05'),r('reemplazo','2026-11-06',null,true)];
 assert.equal(seleccionarConflictosSemana(registros,'2026-11-05',{excluirIds:['propio','reemplazo']}).length,0);
});
test('varios antecedentes conflictivos se conservan, no se elige uno silenciosamente',()=>{
 const a=[r('a','2026-11-05'),r('b','2026-11-06')];
 assert.equal(seleccionarConflictosSemana(a,'2026-11-07').length,2);assert.equal(a.length,2);
});
test('cargar semanas diferentes en el mismo día no genera conflicto por fecha_creacion',()=>{
 const a=[{...r('viejo','2026-11-05'),fecha_creacion:'2026-11-12T15:00:00Z'}];
 assert.equal(seleccionarConflictosSemana(a,'2026-11-12').length,0);
});
test('crear dentro de semana ocupada bloquea antes del envío',()=>assert.equal(conflictoSemanaBloqueante([r('a','2026-11-05')],'2026-11-06'),true));
test('editar contenido de una colisión antigua no agrega otra',()=>assert.equal(conflictoSemanaBloqueante([r('b','2026-11-06')],'2026-11-05',{fechaOriginal:'2026-11-05'}),false));
test('editar hacia otra semana ocupada sí bloquea',()=>assert.equal(conflictoSemanaBloqueante([r('b','2026-11-12')],'2026-11-13',{fechaOriginal:'2026-11-05'}),true));
test('el choque por fecha exacta sigue bloqueado incluso al editar',()=>assert.equal(conflictoSemanaBloqueante([r('b','2026-11-06')],'2026-11-06',{fechaOriginal:'2026-11-05'}),true));
test('semanas entre meses y años no se parten',()=>{
 assert.equal(seleccionarConflictosSemana([r('a','2026-08-31')],'2026-09-06').length,1);
 assert.equal(seleccionarConflictosSemana([r('a','2026-12-31')],'2027-01-03').length,1);
});
test('semana ISO resulta igual con zonas horarias opuestas',()=>{
 const previa=process.env.TZ;
 try {for(const tz of ['America/La_Paz','Pacific/Kiritimati','America/Los_Angeles']){
 process.env.TZ=tz;assert.equal(seleccionarConflictosSemana([r('a','2026-11-08')],'2026-11-02').length,1);
 }}finally{if(previa===undefined)delete process.env.TZ;else process.env.TZ=previa;}
});
test('mensaje pide revisar la fecha real, nunca cambiarla arbitrariamente de semana',()=>{
 const m=mensajeConflictoSemana('2026-11-06');assert.match(m,/fecha real de celebración/);assert.match(m,/2–8 nov/);
 assert.doesNotMatch(m,/seleccion[aá] otra semana|cambi[aá].*otra semana/i);
});
test('reconoce error del trigger como objeto Supabase o Error sin ocultar otros errores',()=>{
 assert.equal(esErrorConflictoSemana({message:'REPORTE_SEMANA_OCUPADA: conflicto'}),true);
 assert.equal(esErrorConflictoSemana(new Error('REPORTE_SEMANA_OCUPADA')),true);
 for(const x of [null,undefined,'texto',{message:1},new Error('otra cosa')])assert.equal(esErrorConflictoSemana(x),false);
});
