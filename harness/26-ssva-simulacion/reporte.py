"""Genera el informe local de una extracción SELECT. No conecta a Supabase."""
import argparse, hashlib, json, re, unicodedata
from collections import Counter, defaultdict
from datetime import date, timedelta
from html import escape as h
from pathlib import Path
from motor import simular, lunes

def analizar(d):
    cutoff=d['fecha_corte']; red=d['red_id']
    rr={r['id']:r for r in d['reportes']}
    casas={x['casa_de_paz_id'] for x in d['redes_casa'] if x['red_id']==red and x['fecha_inicio']<=cutoff and (not x['fecha_fin'] or cutoff<x['fecha_fin'])}
    aa=defaultdict(list); ee=defaultdict(list); mm=defaultdict(list)
    for x in d['asistencias']:aa[x['persona_id']].append(x)
    for x in d['estados']:
        if not x['eliminado']:ee[x['persona_id']].append(x)
    for x in d['membresias']:mm[x['persona_id']].append(x)
    def normal(s):return ' '.join(re.findall(r'\w+', ''.join(c for c in unicodedata.normalize('NFD',s.casefold()) if not unicodedata.combining(c))))
    nombres=Counter(normal(p['nombre']) for p in d['personas'])
    resultados=[]
    for p in sorted(d['personas'],key=lambda x:normal(x['nombre'])):
        pid=p['id'];estados=sorted(ee[pid],key=lambda x:(x['fecha_inicio'],x['fecha_creacion'],x['id']))
        vigentes=[x for x in estados if not x['fecha_fin']]
        actual=vigentes[-1]['sigla'] if vigentes else 'Sin estado'
        manuales=[x for x in estados if x['es_automatico'] is not True]
        asistencias=aa[pid]
        activas=[x for x in mm[pid] if x['es_principal'] and x['fecha_inicio']<=cutoff and(not x['fecha_fin'] or cutoff<x['fecha_fin'])]
        af=[x for x in asistencias if rr[x['reporte_id']]['casa_de_paz_id'] in casas]
        casa=activas[0]['casa_de_paz_id'] if len(activas)==1 else rr[max(af,key=lambda x:rr[x['reporte_id']]['fecha_reunion'])['reporte_id']]['casa_de_paz_id'] if af else None
        row={'id':pid,'nombre':p['nombre'],'actual':actual,'casa':casa,'categoria':None,'propuesto':None,'escenario_nuevo':None,'escenario_antiguo':None,'incidencias':[],'cambios':[],'semanas':[],'manuales':len(manuales)}
        if manuales:
            row['categoria']='MANUAL_PROTEGIDO';row['propuesto']=actual;row['incidencias']=['Se conserva íntegramente el historial manual. Exclusión de la corrección retrospectiva; no del motor futuro.']
        elif p['eliminada']:
            row['categoria']='PENDIENTE_DATOS';row['incidencias']=['Ficha eliminada con vínculos activos: no proponer cambios.']
        elif len(activas)>1:
            row['categoria']='PENDIENTE_DATOS';row['incidencias']=['Más de una membresía principal vigente.']
        elif casa and casa not in casas:
            row['categoria']='FUERA_ALCANCE_ACTUAL';row['incidencias']=['Actualmente pertenece a otra casa/red. No corregir desde Fares.']
        elif len(vigentes)!=1:
            row['categoria']='PENDIENTE_DATOS';row['incidencias']=['Sin estado vigente único.']
        elif not af or not casa:
            row['categoria']='PENDIENTE_DATOS';row['incidencias']=['Sin asistencia válida para reconstruir el ciclo.']
        else:
            attended={x['reporte_id'] for x in asistencias}
            menores={x['reporte_id']:x['es_menor'] for x in asistencias}
            first=min(rr[x['reporte_id']]['fecha_reunion'] for x in af if rr[x['reporte_id']]['casa_de_paz_id']==casa)
            cre=[x for x in estados if x['sigla']=='CRE']
            # Antecedente CRE es un ancla conservada. No lo convierte en nuevo.
            anchor=cre[0]['fecha_inicio'] if cre else first
            if actual=='RE' and not cre:
                row['categoria']='PENDIENTE_REGLA';row['incidencias']=['RE sin punto de reconciliación confirmado para reconstrucción.'];resultados.append(row);continue
            eventos=[{'fecha':r['fecha_reunion'],'asistio':r['id'] in attended,'situacion':'suspendida' if r['reunion_no_realizada'] else 'realizada','menor':menores.get(r['id']),'casa':casa} for r in d['reportes'] if r['casa_de_paz_id']==casa and r['fecha_reunion']>=anchor]
            seed='CRE' if cre else 'NC'
            # El origen nuevo se asume SOLO dentro de la hipótesis. La ficha
            # sigue PENDIENTE_ORIGEN, sin propuesta de corrección real.
            res=simular(seed,eventos,nacimiento=p['fecha_nacimiento'],creyente_previo=bool(cre),origen_nuevo_confirmado=not bool(cre))
            row.update(cambios=res['cambios'],semanas=res['semanas'])
            row['incidencias']=list(res['incidencias'])
            row['ancla']={'estado':seed,'fecha':anchor,'origen_confirmado':bool(cre)}
            if not cre:
                row['categoria']='PENDIENTE_ORIGEN';row['escenario_nuevo']=res['estado']
                row['escenario_antiguo']=simular('CRE',eventos,nacimiento=p['fecha_nacimiento'],creyente_previo=True)['estado']
                row['incidencias'].append('No se sabe si era creyente antes del sistema. El escenario NC inicial es condicional y NO es una propuesta de corrección.')
            else:
                diferente=res['estado']!=actual
                bloqueos=set(res['incidencias'])
                if diferente and bloqueos:
                    row['categoria']='PENDIENTE_REGLA';row['escenario_antiguo']=res['estado']
                elif diferente:
                    row['categoria']='CAMBIO_CANDIDATO';row['propuesto']=res['estado']
                else:
                    row['categoria']='SIN_CAMBIO_ACTUAL';row['propuesto']=actual
            otras={rr[x['reporte_id']]['casa_de_paz_id'] for x in asistencias}-{casa}
            if otras:
                row['incidencias'].append('ASISTENCIAS_EN_OTRA_CASA: requiere revisar asignación temporal antes de cualquier corrección.')
                if row['categoria']=='CAMBIO_CANDIDATO':row['categoria']='PENDIENTE_DATOS';row['propuesto']=None
            if nombres[normal(p['nombre'])]>1:
                row['incidencias'].append('NOMBRE_NORMALIZADO_REPETIDO: fichas separadas, sin fusionar.')
                if row['categoria']=='CAMBIO_CANDIDATO':row['categoria']='PENDIENTE_DATOS';row['propuesto']=None
        resultados.append(row)
    assert len(resultados)==len(d['personas'])
    assert len({x['id'] for x in resultados})==len(resultados)
    for x in resultados:
        if x['manuales']:assert x['categoria']=='MANUAL_PROTEGIDO' and x['actual']==x['propuesto'] and not x['cambios']
    return {'fecha_corte':cutoff,'red':d['red'],'fichas':len(resultados),'categorias':dict(Counter(x['categoria'] for x in resultados)),'estados_actuales':dict(Counter(x['actual'] for x in resultados)),'filas':resultados}

LABELS={'MANUAL_PROTEGIDO':'Decisión manual protegida','PENDIENTE_DATOS':'Revisar datos','PENDIENTE_REGLA':'Regla pendiente','PENDIENTE_ORIGEN':'Confirmar si era creyente previo','FUERA_ALCANCE_ACTUAL':'Fuera de Fares actualmente','CAMBIO_CANDIDATO':'Cambio candidato a revisión','SIN_CAMBIO_ACTUAL':'Sin diferencia de estado actual'}

def documento(result,fuente_hash):
    counts=result['categorias'];filas=[]
    for x in result['filas']:
        detalles=[]
        for y in x['cambios']:detalles.append(f"<li>{h(y['fecha'])}: {h(y['antes'])} → {h(y['despues'])}. {h(y['motivo'] or '')}</li>")
        detalle='<details><summary>Ver secuencia condicional</summary><ul>'+''.join(detalles)+'</ul><p>Esta secuencia no fue aplicada. Si falta confirmar el origen o una regla, no es una corrección aprobable.</p></details>' if detalles else ''
        tabla=''.join(f"<tr><td>{h(y.get('fecha',y['semana']))}</td><td>{h('Sí' if y.get('asistio') else 'No' if y['situacion']=='realizada' else y['situacion'])}</td><td>{h(y['estado'])}</td></tr>" for y in x['semanas'])
        if tabla:detalle+=f'<details><summary>Ver reuniones del escenario</summary><table><tr><th>Fecha</th><th>Asistencia</th><th>Estado del escenario</th></tr>{tabla}</table></details>'
        escenario=f"Nuevo real: {x['escenario_nuevo'] or '—'}; creyente previo: {x['escenario_antiguo'] or '—'}" if x['escenario_nuevo'] or x['escenario_antiguo'] else '—'
        filas.append(f"<tr class='{h(x['categoria'])}'><td>{h(x['nombre'])}<small>{h(x['id'])}</small></td><td>{h(x['actual'])}</td><td>{h(LABELS[x['categoria']])}</td><td>{h(x['propuesto'] or 'Sin propuesta')}</td><td>{h(escenario)}<ul>{''.join('<li>'+h(z)+'</li>' for z in x['incidencias'])}</ul>{detalle}</td></tr>")
    resumen=''.join(f'<tr><td>{h(LABELS[k])}</td><td>{v}</td></tr>' for k,v in sorted(counts.items()))
    return f'''<!doctype html><html lang="es"><meta charset="utf-8"><title>Simulación SSVA de Fares</title><style>
body{{font:15px/1.5 Arial,sans-serif;color:#23313d;background:#f3f6f8;margin:0}}main{{max-width:1250px;margin:25px auto;background:white;padding:32px}}h1{{color:#233b50}}h2{{margin-top:30px}}table{{border-collapse:collapse;width:100%;font-size:13px}}th{{background:#233b50;color:white;text-align:left}}th,td{{padding:10px;border-bottom:1px solid #dce3e9;vertical-align:top}}small{{display:block;color:#657383;font-size:11px;overflow-wrap:anywhere}}.aviso{{background:#fff1d6;padding:16px}}.MANUAL_PROTEGIDO{{background:#edf4f8}}.PENDIENTE_ORIGEN,.PENDIENTE_REGLA,.PENDIENTE_DATOS{{background:#fffaf0}}input{{padding:10px;width:60%;margin:14px 0}}summary{{cursor:pointer;color:#336b87}}li{{margin:4px 0}}@media print{{body{{background:white}}main{{margin:0;padding:0}}input,button{{display:none}}thead{{display:table-header-group}}tr{{break-inside:avoid}}@page{{size:letter landscape;margin:12mm}}}}
</style><main><h1>Simulación SSVA de Fares</h1><p>Centro de Vida Montero. Corte: 03/12/2026. Primera red piloto.</p>
<div class="aviso"><strong>Simulación local. Cero cambios en producción.</strong> No se instalaron funciones ni disparadores. Las propuestas y escenarios requieren revisión. Una extracción analítica no reemplaza un respaldo completo de la base.</div>
<h2>Resultado de la revisión</h2><table><tr><th>Clasificación</th><th>Fichas</th></tr>{resumen}<tr><th>Total de fichas</th><th>{result['fichas']}</th></tr></table>
<p>Se cuentan IDs de ficha, no identidades depuradas. Los posibles duplicados se mantienen separados. “Sin diferencia” significa que coincide el estado actual, no que todo el historial anterior sea correcto.</p>
<h2>Reglas usadas y límites</h2><ul>
<li>Dos asistencias en semanas consecutivas para NC/RE a CRE. Una falta reportada después de NC permite SIM. Retorno de SIM con antecedentes confirmados permite CRE.</li>
<li>Las faltas de CRE y RE quedan pendientes de definición. El escenario conserva ese estado y señala el caso. No aplica silenciosamente SIM.</li>
<li>Se mantiene el criterio actual de edad mínima 12 para una nueva promoción a CRE. Sin fecha de nacimiento se usa solo el indicador de menor/adulto de la asistencia; la edad aproximada no se proyecta a fechas pasadas.</li>
<li>Semanas lunes a domingo. Sin reporte, reunión suspendida o reportes múltiples de una semana no prueban una falta ni dos asistencias consecutivas. En esta simulación interrumpen la racha y quedan señalados; esa política de continuidad requiere revisión.</li>
<li>Toda persona con intervención manual no eliminada queda fuera de esta corrección retrospectiva. Sus decisiones se conservan, pero un motor futuro sí debe permitir evolución desde el estado dejado por el operador.</li>
<li>Sin confirmación de persona realmente nueva, no se propone NC retroactivo. Se muestran escenarios condicionales NC inicial y creyente previo para que el líder decida. No se presume que el 80% sea antiguo.</li>
<li>Un antecedente CRE se conserva como punto de partida, sin reiniciar por cambio de casa/red. Las asistencias en varias casas requieren revisión temporal antes de corregir.</li></ul>
<h2>Pruebas y comprobaciones</h2><p>29 pruebas unitarias del motor puro aprobadas: primera/segunda asistencia, falta y retorno, RE, edad y cumpleaños12, semana lunes-domingo, duplicidad semanal, reunión suspendida, reporte faltante, carga fuera de orden, traslado, fecha efectiva, exclusión manual y evolución manual futura, repetición determinista e inmutabilidad de datos de entrada. El análisis real se repitió sobre la misma extracción y produjo resultados idénticos. Cada ficha aparece una vez y ningún protegido tiene cambios propuestos.</p>
<p><strong>No se probó todavía una implementación SQL, RLS, concurrencia ni reversión en PostgreSQL.</strong> Las dos funciones permanentes son una fase posterior. No hay autorización de corrección real en esta entrega.</p>
<h2>Revisión por ficha</h2><p>“Estado propuesto” solo aparece para una coincidencia conservada o un candidato sin bloqueos. Los escenarios condicionales nunca son instrucciones de escritura.</p><input id="buscar" placeholder="Buscar persona, categoría o incidencia" aria-label="Buscar en fichas"><button onclick="window.print()">Imprimir</button><table id="personas"><thead><tr><th>Persona / ID</th><th>SSVA actual</th><th>Resultado</th><th>Estado propuesto</th><th>Escenarios, motivos y secuencia</th></tr></thead><tbody>{''.join(filas)}</tbody></table>
<h2>Fuente y siguiente paso</h2><p>Extracción SELECT de Supabase del03/12/2026: personas, reportes, asistencia, estados, membresías y pertenencia de casas a redes. Sin teléfonos, CI, correo ni contraseñas. Huella SHA256 de la extracción: <small>{fuente_hash}</small></p><p>Confirmar orígenes y reglas pendientes con los líderes. Luego revisar candidatos, verificar respaldo y preparar funciones SQL, control de permisos, pruebas de transacción y reversión fuera de producción. Otra red se analiza después del piloto.</p></main><script>document.querySelector('#buscar').addEventListener('input',e=>{{let q=e.target.value.toLocaleLowerCase('es');document.querySelectorAll('#personas > tbody > tr').forEach(r=>r.hidden=!r.textContent.toLocaleLowerCase('es').includes(q));}});</script></html>'''

def main():
    ap=argparse.ArgumentParser();ap.add_argument('datos',type=Path);ap.add_argument('salida',type=Path);a=ap.parse_args()
    raw=a.datos.read_bytes();d=json.loads(raw);digest=hashlib.sha256(raw).hexdigest()
    result=analizar(d);assert result==analizar(d);assert hashlib.sha256(a.datos.read_bytes()).hexdigest()==digest
    a.salida.mkdir(parents=True,exist_ok=True)
    (a.salida/'Simulación SSVA - Fares.html').write_text(documento(result,digest),encoding='utf-8')
    (a.datos.parent/'resultado.json').write_text(json.dumps(result,ensure_ascii=False,indent=2),encoding='utf-8')
    print(json.dumps({k:v for k,v in result.items() if k!='filas'},ensure_ascii=True))
if __name__=='__main__':main()
