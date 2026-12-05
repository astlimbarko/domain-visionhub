"""Motor puro de escenarios SSVA. No contiene acceso a base de datos ni escrituras.

Propuesta para simulación, NO implementación del comportamiento vigente.
Las políticas ambiguas se devuelven como incidencias y nunca se resuelven solas.
"""
from datetime import date, timedelta
from copy import deepcopy


def lunes(fecha):
    d = date.fromisoformat(fecha)
    return (d - timedelta(days=d.weekday())).isoformat()


def edad_en(nacimiento, fecha):
    if not nacimiento:
        return None
    n, f = date.fromisoformat(nacimiento), date.fromisoformat(fecha)
    return f.year - n.year - ((f.month, f.day) < (n.month, n.day))


def simular(estado_inicial, reuniones, *, nacimiento=None, creyente_previo=False,
            origen_nuevo_confirmado=False, proteger_manual=False,
            visitas_para_cre=2, ausencias_para_sim=1, edad_minima=12):
    """Evalúa semanas completas; CRE/RE ausentes quedan pendientes de regla.

    reuniones: fecha, asistio, situacion (realizada/suspendida/sin_reporte),
    menor (respaldo booleano del reporte), casa y manual opcionales.
    No usa reloj actual. Protege el snapshot manual en corrección retrospectiva.
    """
    if visitas_para_cre != 2 or ausencias_para_sim != 1:
        raise ValueError('Esta simulación está fijada a los criterios leídos: 2/1')
    if estado_inicial not in {'SIM', 'NC', 'CRE', 'RE'}:
        raise ValueError('Estado inicial no habilitado')
    if proteger_manual:
        return {'estado': estado_inicial, 'cambios': [], 'incidencias': ['MANUAL_PROTEGIDO'], 'semanas': []}
    rr = sorted(deepcopy(reuniones), key=lambda x: (x['fecha'], str(x.get('casa', ''))))
    por_semana = {}
    for r in rr:
        por_semana.setdefault(lunes(r['fecha']), []).append(r)
    estado = estado_inicial
    cambios, incidencias, semanas = [], set(), []
    consecutivas, faltas = 0, 0
    anterior = None
    if estado == 'NC' and not origen_nuevo_confirmado:
        incidencias.add('ORIGEN_NUEVO_NO_CONFIRMADO')
    for semana, registros in sorted(por_semana.items()):
        if anterior and (date.fromisoformat(semana) - date.fromisoformat(anterior)).days != 7:
            consecutivas, faltas = 0, 0
            incidencias.add('SEMANA_SIN_REPORTE')
        anterior = semana
        if len(registros) != 1:
            incidencias.add('REPORTES_MULTIPLES_MISMA_SEMANA')
            consecutivas, faltas = 0, 0
            semanas.append({'semana': semana, 'estado': estado, 'situacion': 'ambigua'})
            continue
        r = registros[0]
        antes = estado
        if r.get('manual'):
            estado = r['manual']  # Punto de partida futuro; no se reinterpreta como RE.
            consecutivas, faltas = 0, 0
            origen_nuevo_confirmado = estado == 'NC' or origen_nuevo_confirmado
            cambios.append({'fecha': r['fecha'], 'antes': antes, 'despues': estado, 'motivo': 'DECISION_MANUAL_FUTURA'})
            antes = estado
        situacion = r.get('situacion', 'realizada')
        if situacion != 'realizada':
            consecutivas, faltas = 0, 0
            incidencias.add('SEMANA_SIN_REPORTE' if situacion == 'sin_reporte' else 'REUNION_SUSPENDIDA')
            semanas.append({'semana': semana, 'fecha': r['fecha'], 'estado': estado, 'situacion': situacion})
            continue
        motivo = None
        if r['asistio']:
            consecutivas += 1
            faltas = 0
            edad = edad_en(nacimiento, r['fecha'])
            edad_habilitada = edad >= edad_minima if edad is not None else r.get('menor') is False
            promover = (estado in {'NC', 'RE'} and consecutivas >= visitas_para_cre)
            if estado == 'SIM':
                promover = creyente_previo or origen_nuevo_confirmado
                if not promover:
                    incidencias.add('ANTECEDENTES_NO_CONFIRMADOS')
            if promover:
                if edad_habilitada:
                    estado = 'CRE'
                    motivo = 'RETORNO_CON_ANTECEDENTES' if antes == 'SIM' else 'DOS_ASISTENCIAS_CONSECUTIVAS'
                    creyente_previo = True
                else:
                    incidencias.add('MENOR_DE_12' if edad is not None and edad < edad_minima or r.get('menor') is True else 'EDAD_NO_CONFIRMADA')
        else:
            consecutivas = 0
            faltas += 1
            if estado == 'NC' and faltas >= ausencias_para_sim:
                estado, motivo = 'SIM', 'UNA_FALTA_REPORTADA_DESPUES_DE_NC'
            elif estado in {'CRE', 'RE'}:
                incidencias.add('REGLA_FALTA_' + estado + '_PENDIENTE')
        if estado != antes:
            cambios.append({'fecha': r['fecha'], 'antes': antes, 'despues': estado, 'motivo': motivo})
        semanas.append({'semana': semana, 'fecha': r['fecha'], 'asistio': r['asistio'], 'estado': estado, 'situacion': situacion})
    return {'estado': estado, 'cambios': cambios, 'incidencias': sorted(incidencias), 'semanas': semanas}
