import unittest
from reporte import analizar

def datos(manual=False):
    return {'fecha_corte':'2026-12-03','red_id':'red','red':'Fares',
    'personas':[{'id':'p','nombre':'Prueba','eliminada':False,'fecha_nacimiento':'1990-01-01'}],
    'estados':[{'id':'s','persona_id':'p','sigla':'NC','fecha_inicio':'2026-11-05','fecha_fin':None,'fecha_creacion':'2026-11-05','es_automatico':not manual,'eliminado':False}],
    'membresias':[], 'redes_casa':[{'casa_de_paz_id':'c','red_id':'red','fecha_inicio':'2026-08-21','fecha_fin':None}],
    'reportes':[{'id':str(i),'casa_de_paz_id':'c','fecha_reunion':f,'reunion_no_realizada':False} for i,f in enumerate(['2026-11-05','2026-11-12','2026-11-19','2026-11-26'])],
    'asistencias':[{'persona_id':'p','reporte_id':str(i),'es_menor':False} for i in [0,3]]}

class PruebasReporte(unittest.TestCase):
    def test_hipotesis_nuevo_retorna_cre_sin_proponer(self):
        r=analizar(datos())['filas'][0]
        self.assertEqual(r['categoria'],'PENDIENTE_ORIGEN')
        self.assertIsNone(r['propuesto'])
        self.assertEqual(r['escenario_nuevo'],'CRE')
        self.assertEqual([x['despues'] for x in r['cambios']],['SIM','CRE'])
    def test_manual_no_recibe_hipotesis_ni_correccion(self):
        r=analizar(datos(True))['filas'][0]
        self.assertEqual(r['categoria'],'MANUAL_PROTEGIDO')
        self.assertEqual(r['propuesto'],'NC')
        self.assertIsNone(r['escenario_nuevo'])
        self.assertEqual(r['cambios'],[])

if __name__=='__main__':unittest.main()
