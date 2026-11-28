import { CdpEmblem } from '@/preview-ui/CdpEmblem';
import { Box, Card, CardActionArea, CardContent, Typography } from '@mui/material';
import type { ReactNode } from 'react';
import type { LucideIcon } from 'lucide-react';
import { ArrowDown, ArrowUp, ChevronRight, Minus, MoreVertical } from 'lucide-react';

export type TendenciaIndicador = 'positiva' | 'negativa' | 'neutral';

interface Props {
  icon: LucideIcon;
  label: string;
  color: string;
  valor: ReactNode;
  descripcion: string;
  variacion?: { texto: string; tendencia: TendenciaIndicador } | null;
  onClick?: () => void;
  compacto?: boolean;
  indicadorMovil?: boolean;
  indicadorEscritorio?: boolean;
}

const ICONO_TENDENCIA: Record<TendenciaIndicador, LucideIcon> = {
  positiva: ArrowUp,
  negativa: ArrowDown,
  neutral: Minus,
};

const COLOR_TENDENCIA: Record<TendenciaIndicador, string> = {
  positiva: '#18a66a',
  negativa: '#e5484d',
  neutral: '#8a94a6',
};

/**
 * Card de indicador estilo "SaaS claro" -- pedido puntual del owner
 * (2026-09-08) a partir de una spec de diseño (fondo pastel, ícono en caja de
 * color pleno, número grande, indicador de variación, blob decorativo).
 * Usada en las 13 cards del dashboard (pedido explícito: "deben aplicarse a
 * todas las cards", no solo las 4 originales). Deliberadamente NO es una
 * variante de `KpiMosaico` (`DashboardUI.tsx`): el lenguaje visual es opuesto
 * (fondo claro vs. degradado oscuro pleno), así que se mantiene como
 * componente local de este dashboard -- no toca el sistema compartido que
 * usan Red/Supervisor/Pastor. Fijo en modo claro a propósito (la spec es
 * explícitamente un look claro/pastel, no hay equivalente oscuro pedido).
 *
 * Tamaño compacto (2026-09-08, segundo ajuste): la primera versión era
 * demasiado grande ("no deben ocupar todo el campo, así se ve mejor en
 * matriz") y el ícono resaltaba de más -- se achicó todo (caja de ícono,
 * ícono, número, padding, alto) para que entren 4 por fila como antes.
 */
export function CardIndicadorPastel({ icon: Icon, label, color, valor, descripcion, variacion, onClick, compacto = false, indicadorMovil = false, indicadorEscritorio = false }: Props) {
  const fondo = `color-mix(in oklab, ${color} 8%, white)`;
  const borde = `color-mix(in oklab, ${color} 14%, white)`;
  const IconoTendencia = variacion ? ICONO_TENDENCIA[variacion.tendencia] : null;

  if (indicadorEscritorio) {
    const contenidoEscritorio = (
      <CardContent sx={{ p: 2.5, '&:last-child': { pb: 2.5 } }}>
        <Box sx={{ display: 'flex', alignItems: 'center', gap: 1.5, mb: 2 }}>
          <Box sx={{ display: 'grid', placeItems: 'center', width: 36, height: 36, borderRadius: 1.5,
            color, bgcolor: 'transparent' }}>
            <CdpEmblem icon={Icon} label={label} />
          </Box>
          <Typography component="h3" variant="body2" sx={{ fontWeight: 600, color: 'var(--foreground)' }}>{label}</Typography>
        </Box>
        <Typography component="p" sx={{ fontSize: 30, fontWeight: 650, lineHeight: 1.1, fontVariantNumeric: 'tabular-nums', color: 'var(--foreground)' }}>{valor}</Typography>
        <Typography component="p" variant="body2" sx={{ mt: .75, color: 'var(--muted-foreground)' }}>{descripcion}</Typography>
        {variacion && <Typography component="p" variant="caption" sx={{ display: 'block', mt: 1, color: 'var(--muted-foreground)' }}>{variacion.texto}</Typography>}
      </CardContent>
    );
    return (
      <Card variant="outlined" className="cdp-desktop-indicador"
        sx={{ height: '100%', bgcolor: 'var(--card)', borderColor: 'var(--border)', borderRadius: 2, boxShadow: 'none' }}>
        {onClick
          ? <CardActionArea onClick={onClick} sx={{ height: '100%', display: 'block', textAlign: 'start' }}>{contenidoEscritorio}</CardActionArea>
          : contenidoEscritorio}
      </Card>
    );
  }

  if (indicadorMovil) {
    const contenidoMovil = (
      <>
        <span className="cdp-indicadores-cifra-iconos" aria-hidden="true">
          <CdpEmblem icon={Icon} label={label} size={24} />
          {onClick && <ChevronRight size={16} />}
        </span>
        <strong>{valor}</strong>
        <span className="cdp-indicadores-cifra-label">{label}</span>
        <span className="cdp-indicadores-cifra-nota">{descripcion}</span>
        {variacion && IconoTendencia && (
          <span className="cdp-indicadores-cifra-nota">
            <IconoTendencia size={13} aria-label={variacion.tendencia} />
            {variacion.texto}
          </span>
        )}
      </>
    );
    return onClick
      ? <button type="button" className="cdp-indicadores-cifra" onClick={onClick}>{contenidoMovil}</button>
      : <div className="cdp-indicadores-cifra">{contenidoMovil}</div>;
  }

  if (compacto && !onClick) {
    return (
      <div className="cdp-evangelismo-metric">
        <span aria-hidden="true" className="cdp-evangelismo-metric-icon"><CdpEmblem icon={Icon} label={label} size={36} fallback={<Icon size={18} />} /></span>
        <div>
          <p className="cdp-evangelismo-metric-label">{label}</p>
          <p className="cdp-evangelismo-metric-note">{descripcion}</p>
          {variacion && IconoTendencia && (
            <p className="cdp-evangelismo-metric-note"><IconoTendencia size={12} aria-hidden="true" />{variacion.texto}</p>
          )}
        </div>
        <strong>{valor}</strong>
      </div>
    );
  }

  const contenido = (
    <>
      {/* Decoración: 3 curvas superpuestas (radial-gradient, no un rectángulo
          ni un linear-gradient plano) que nacen de la esquina inferior
          derecha y se desvanecen hacia el centro -- pedido explícito del
          owner (2026-09-08). El clip final lo da `overflow-hidden` de la
          card misma, no hace falta uno propio acá. */}
      <div className="pointer-events-none absolute right-0 bottom-0 h-[52%] w-[40%]" aria-hidden="true">
        <div
          className="absolute -right-[12%] -bottom-[18%] h-[95%] w-[95%] rounded-full"
          style={{ background: `radial-gradient(circle at 68% 68%, color-mix(in oklab, ${color} 16%, transparent) 0%, transparent 72%)` }}
        />
        <div
          className="absolute -right-[2%] -bottom-[6%] h-[62%] w-[62%] rounded-full"
          style={{ background: `radial-gradient(circle at 72% 72%, color-mix(in oklab, ${color} 32%, transparent) 0%, transparent 74%)` }}
        />
        <div
          className="absolute right-[4%] bottom-[2%] h-[34%] w-[34%] rounded-full"
          style={{ background: `radial-gradient(circle at 76% 76%, color-mix(in oklab, ${color} 48%, transparent) 0%, transparent 76%)` }}
        />
      </div>

      <div className="relative flex items-start justify-between">
        <span
          className="flex h-10 w-10 items-center justify-center rounded-xl text-white shadow-[0_4px_10px_-4px_rgba(0,0,0,0.35)]"
          style={{ background: `linear-gradient(135deg, ${color} 0%, color-mix(in oklab, ${color} 80%, #000) 100%)` }}
        >
          <Icon className="h-4.5 w-4.5" strokeWidth={2} />
        </span>
        <MoreVertical className="h-4 w-4 shrink-0 text-[#8a94a6] transition-colors hover:text-[#5b6472]" />
      </div>

      <div className="relative flex flex-col gap-1">
        <p className="text-[11px] font-bold tracking-[0.06em] text-[#5b6472] uppercase">{label}</p>
        <p className="text-[30px] leading-none font-extrabold tracking-tight text-[#152238] tabular-nums">{valor}</p>
        <p className="truncate text-[13px] text-[#6b7688]">{descripcion}</p>
      </div>

      <div className="relative h-[16px]">
        {variacion && IconoTendencia && (
          <p className="flex items-center gap-1 text-[12px] font-semibold" style={{ color: COLOR_TENDENCIA[variacion.tendencia] }}>
            <IconoTendencia className="h-3 w-3" />
            {variacion.texto}
          </p>
        )}
      </div>
    </>
  );

  // Bug real reportado (2026-09-13): tocar la card en celular dejaba un
  // anillo de foco pegado hasta el próximo toque en otro lado -- es un
  // <button> nativo sin resetear el outline del navegador, a diferencia del
  // <Button> compartido (ui/button.tsx) que ya usa outline-none +
  // focus-visible (solo se marca con teclado, no al tocar/clickear).
  const clases = `group relative flex min-h-[164px] flex-col justify-between overflow-hidden rounded-2xl border p-4 text-left shadow-[0_6px_18px_rgba(15,23,42,0.06)] outline-none transition-all duration-200 focus-visible:ring-3 focus-visible:ring-ring/50${
    onClick ? ' cursor-pointer hover:-translate-y-0.5 hover:shadow-[0_10px_22px_rgba(15,23,42,0.1)]' : ''
  }`;

  if (onClick) {
    return (
      <button type="button" onClick={onClick} className={clases} style={{ background: fondo, borderColor: borde }}>
        {contenido}
      </button>
    );
  }
  return (
    <div className={clases} style={{ background: fondo, borderColor: borde }}>
      {contenido}
    </div>
  );
}
