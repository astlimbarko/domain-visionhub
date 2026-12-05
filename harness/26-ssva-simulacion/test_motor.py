import unittest
from copy import deepcopy
from motor import simular, lunes, edad_en

def reunion(fecha, asistio=True, **kw):
    return {'fecha': fecha, 'asistio': asistio, **kw}

class PruebasSSVA(unittest.TestCase):
    def ejecutar(self, estado, rr, **kw):
        return simular(estado, rr, nacimiento='1990-01-01', **kw)

    def test_primera_nc_no_promueve(self):
        self.assertEqual(self.ejecutar('NC', [reunion('2026-11-05')], origen_nuevo_confirmado=True)['estado'], 'NC')
    def test_segunda_consecutiva_cre(self):
        self.assertEqual(self.ejecutar('NC', [reunion('2026-11-05'), reunion('2026-11-12')], origen_nuevo_confirmado=True)['estado'], 'CRE')
    def test_una_falta_nc_sim(self):
        self.assertEqual(self.ejecutar('NC', [reunion('2026-11-05'), reunion('2026-11-12', False)], origen_nuevo_confirmado=True)['estado'], 'SIM')
    def test_retorno_sim_cre_meses_despues(self):
        r=self.ejecutar('NC', [reunion('2026-08-27'), reunion('2026-09-03', False), reunion('2026-11-26')], origen_nuevo_confirmado=True)
        self.assertEqual(r['estado'], 'CRE');self.assertNotIn('RE', [x['despues'] for x in r['cambios']])
    def test_re_dos_asistencias_cre(self):
        self.assertEqual(self.ejecutar('RE', [reunion('2026-11-05'), reunion('2026-11-12')])['estado'], 'CRE')
    def test_re_una_asistencia_se_conserva(self):
        self.assertEqual(self.ejecutar('RE', [reunion('2026-11-05')])['estado'], 'RE')
    def test_re_falta_pendiente(self):
        r=self.ejecutar('RE', [reunion('2026-11-05', False)]);self.assertEqual(r['estado'], 'RE');self.assertIn('REGLA_FALTA_RE_PENDIENTE',r['incidencias'])
    def test_cre_falta_pendiente(self):
        r=self.ejecutar('CRE', [reunion('2026-11-05',False)]);self.assertEqual(r['estado'],'CRE');self.assertIn('REGLA_FALTA_CRE_PENDIENTE',r['incidencias'])
    def test_sim_antecedente_cre_retorna(self):
        self.assertEqual(self.ejecutar('SIM',[reunion('2026-11-05')],creyente_previo=True)['estado'],'CRE')
    def test_sim_sin_antecedentes_no_inventa_nc(self):
        r=self.ejecutar('SIM',[reunion('2026-11-05'),reunion('2026-11-12')]);self.assertEqual(r['estado'],'SIM');self.assertIn('ANTECEDENTES_NO_CONFIRMADOS',r['incidencias'])
    def test_origen_no_confirmado_se_advierte(self):
        self.assertIn('ORIGEN_NUEVO_NO_CONFIRMADO',self.ejecutar('NC',[reunion('2026-11-05')])['incidencias'])
    def test_manual_retro_protegido(self):
        r=self.ejecutar('NC',[reunion('2026-11-05'),reunion('2026-11-12')],proteger_manual=True);self.assertEqual(r['estado'],'NC');self.assertEqual(r['cambios'],[])
    def test_manual_futuro_evoluciona(self):
        r=self.ejecutar('CRE',[reunion('2026-11-05',manual='NC'),reunion('2026-11-12')]);self.assertEqual(r['estado'],'CRE');self.assertEqual(r['cambios'][0]['despues'],'NC')
    def test_menor_no_promueve(self):
        r=simular('NC',[reunion('2026-11-05'),reunion('2026-11-12')],nacimiento='2020-01-01');self.assertEqual(r['estado'],'NC');self.assertIn('MENOR_DE_12',r['incidencias'])
    def test_doce_anos_exactos(self):
        r=simular('NC',[reunion('2026-11-05'),reunion('2026-11-12')],nacimiento='2014-11-12');self.assertEqual(r['estado'],'CRE')
    def test_edad_desconocida_pendiente(self):
        r=simular('RE',[reunion('2026-11-05'),reunion('2026-11-12')]);self.assertEqual(r['estado'],'RE');self.assertIn('EDAD_NO_CONFIRMADA',r['incidencias'])
    def test_es_menor_false_respaldo(self):
        r=simular('RE',[reunion('2026-11-05',menor=False),reunion('2026-11-12',menor=False)]);self.assertEqual(r['estado'],'CRE')
    def test_no_realizada_no_es_falta(self):
        r=self.ejecutar('NC',[reunion('2026-11-05'),reunion('2026-11-12',False,situacion='suspendida')]);self.assertEqual(r['estado'],'NC')
    def test_sin_reporte_no_es_falta(self):
        r=self.ejecutar('NC',[reunion('2026-11-05'),reunion('2026-11-19')]);self.assertEqual(r['estado'],'NC');self.assertIn('SEMANA_SIN_REPORTE',r['incidencias'])
    def test_dos_reportes_semana_no_son_dos_semanas(self):
        r=self.ejecutar('NC',[reunion('2026-11-05'),reunion('2026-11-06')]);self.assertEqual(r['estado'],'NC');self.assertIn('REPORTES_MULTIPLES_MISMA_SEMANA',r['incidencias'])
    def test_carga_fuera_orden_no_cambia_resultado(self):
        a=[reunion('2026-11-05'),reunion('2026-11-12')];self.assertEqual(self.ejecutar('NC',a),self.ejecutar('NC',list(reversed(a))))
    def test_traslado_no_reinicia_cre(self):
        r=self.ejecutar('CRE',[reunion('2026-11-05',casa='origen'),reunion('2026-11-12',casa='destino')]);self.assertEqual(r['estado'],'CRE');self.assertEqual(r['cambios'],[])
    def test_idempotencia_y_no_muta_fuente(self):
        a=[reunion('2026-11-05'),reunion('2026-11-12')];b=deepcopy(a);x=self.ejecutar('NC',a);self.assertEqual(x,self.ejecutar('NC',a));self.assertEqual(a,b)
    def test_fecha_efectiva_no_fecha_actual(self):
        r=self.ejecutar('NC',[reunion('2026-11-05'),reunion('2026-11-12')]);self.assertEqual(r['cambios'][0]['fecha'],'2026-11-12')
    def test_estado_deshabilitado_rechazado(self):
        with self.assertRaises(ValueError):self.ejecutar('DA',[])
    def test_umbral_no_autorizado_rechazado(self):
        with self.assertRaises(ValueError):self.ejecutar('NC',[],ausencias_para_sim=2)
    def test_lunes_domingo(self):
        self.assertEqual(lunes('2026-11-09'),lunes('2026-11-15'));self.assertNotEqual(lunes('2026-11-08'),lunes('2026-11-09'))

if __name__=='__main__':unittest.main(verbosity=2)
