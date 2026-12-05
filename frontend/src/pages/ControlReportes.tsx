import { Tabs, TabsContent, TabsList, TabsTrigger } from '@/components/ui/tabs';
import { Skeleton } from '@/components/ui/skeleton';
import { ProximamentePlaceholder } from '@/components/shared/ProximamentePlaceholder';
import { ControlReportesVista } from '@/components/reporte/ControlReportesVista';
import { MegafiestasRedVista } from '@/components/reporte/MegafiestasRedVista';
import { useContextoActivo } from '@/hooks/useContextoActivo';

/**
 * Control de Reportes de la Red seleccionada en el ContextoActivo.
 * El backend mantiene la restriccion real mediante RPC y RLS.
 */
export function ControlReportes() {
  const { contextoActivo, cargando } = useContextoActivo();
  const redActiva = contextoActivo?.alcance === 'RED' ? contextoActivo.redId : undefined;

  if (cargando) {
    return (
      <div className="flex flex-col gap-4">
        <Skeleton className="h-10 w-48 rounded-xl" />
        <Skeleton className="h-64 w-full rounded-2xl" />
      </div>
    );
  }

  if (!redActiva) {
    return (
      <ProximamentePlaceholder
        titulo="Control de Reportes"
        descripcion="No hay una Red activa para mostrar su control de reportes."
      />
    );
  }

  return (
    <Tabs key={redActiva} defaultValue="entregas" className="gap-3">
      <TabsList aria-label="Control de reportes">
        <TabsTrigger value="entregas">Entregas</TabsTrigger>
        <TabsTrigger value="megafiestas">Megafiestas</TabsTrigger>
      </TabsList>
      <TabsContent value="entregas" forceMount className="data-[state=inactive]:hidden">
        <ControlReportesVista redId={redActiva} compacto />
      </TabsContent>
      <TabsContent value="megafiestas" forceMount className="data-[state=inactive]:hidden">
        <MegafiestasRedVista redId={redActiva} />
      </TabsContent>
    </Tabs>
  );
}
