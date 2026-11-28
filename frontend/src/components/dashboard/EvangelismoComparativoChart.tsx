import { Bar, BarChart, Cell, CartesianGrid, LabelList, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts';
import { Box, LinearProgress, Typography } from '@mui/material';
import { DesktopChartSummary, DesktopChartTooltip } from './DesktopChartUI';

interface Props {
  evangelizados: number;
  meta: number | null;
  escritorio?: boolean;
}

/**
 * Evangelizados del mes vs. meta (si hay una definida). El prototipo mostraba
 * "Contactos"/"Conversiones" pero esos conceptos no existen en el modelo de
 * datos actual (solo se registra evangelismo, sin distinguir contacto vs.
 * conversión) — se compara contra la meta real en su lugar.
 */
export function EvangelismoComparativoChart({ evangelizados, meta, escritorio = false }: Props) {
  const datos = [
    { name: 'Evangelizados', value: evangelizados, fill: 'var(--chart-3)' },
    ...(meta !== null ? [{ name: 'Meta', value: meta, fill: '#06b6d4' }] : []),
  ];
  const pctMeta = meta !== null && meta > 0 ? Math.round((evangelizados / meta) * 100) : null;

  if (escritorio) {
    return (
      <Box>
        <DesktopChartSummary items={[
          { label: 'Evangelizados', value: String(evangelizados) },
          { label: 'Meta del período', value: meta === null ? 'Sin definir' : String(meta) },
        ]} />
        <Box sx={{ height: 160, minWidth: 0 }}>
          <ResponsiveContainer width="100%" height="100%">
            <BarChart accessibilityLayer layout="vertical" data={datos} margin={{ top: 8, right: 32, left: 0, bottom: 0 }}>
              <CartesianGrid horizontal={false} stroke="var(--border)" strokeDasharray="3 5" />
              <XAxis type="number" allowDecimals={false} tickLine={false} axisLine={false} tick={{ fill: 'var(--muted-foreground)', fontSize: 11 }} />
              <YAxis type="category" dataKey="name" width={105} tickLine={false} axisLine={false} tick={{ fill: 'var(--foreground)', fontSize: 12 }} />
              <Tooltip cursor={{ fill: 'var(--muted)', opacity: .4 }} content={({ active, payload, label }) => (
                <DesktopChartTooltip active={active} label={String(label ?? '')} items={(payload ?? []).map(p => ({ name: 'Personas', value: String(p.value ?? 0) }))} />
              )} />
              <Bar dataKey="value" radius={[0, 6, 6, 0]} maxBarSize={24} isAnimationActive={false}>
                {datos.map((d, i) => <Cell key={d.name} fill={i === 0 ? '#d99c20' : '#6688a9'} />)}
                <LabelList dataKey="value" position="right" style={{ fill: 'var(--foreground)', fontSize: 12, fontWeight: 600 }} />
              </Bar>
            </BarChart>
          </ResponsiveContainer>
        </Box>
        {pctMeta !== null ? (
          <Box sx={{ mt: 2 }}>
            <Typography sx={{ fontSize: 12, color: 'var(--foreground)', mb: 1 }}>{pctMeta}% de la meta alcanzado{pctMeta >= 100 ? ' · Meta cumplida' : ''}</Typography>
            <LinearProgress variant="determinate" value={Math.min(100, Math.max(0, pctMeta))} aria-label="Avance hacia la meta de evangelismo"
              sx={{ height: 6, borderRadius: 3, bgcolor: 'var(--muted)', '& .MuiLinearProgress-bar': { bgcolor: '#d99c20', borderRadius: 3 } }} />
          </Box>
        ) : <Typography sx={{ mt: 2, fontSize: 12, color: 'var(--muted-foreground)' }}>Todavía no definiste una meta de evangelismo para este período.</Typography>}
      </Box>
    );
  }

  return (
    <div className="flex flex-col gap-2">
      <div className="h-64 w-full">
        <ResponsiveContainer width="100%" height="100%">
          <BarChart data={datos} margin={{ top: 20, right: 8, left: -20, bottom: 0 }}>
            <CartesianGrid strokeDasharray="3 3" stroke="var(--border)" vertical={false} />
            <XAxis dataKey="name" stroke="var(--muted-foreground)" fontSize={12} tickLine={false} axisLine={false} />
            <YAxis stroke="var(--muted-foreground)" fontSize={11} tickLine={false} axisLine={false} width={28} allowDecimals={false} />
            <Tooltip
              contentStyle={{
                background: 'var(--popover)',
                border: '1px solid var(--border)',
                borderRadius: 12,
                fontSize: 12,
                color: 'var(--popover-foreground)',
              }}
            />
            <Bar dataKey="value" radius={[8, 8, 0, 0]}>
              <LabelList dataKey="value" position="top" style={{ fontSize: 12, fontWeight: 600, fill: 'var(--foreground)' }} />
              {datos.map((d, i) => (
                <Cell key={i} fill={d.fill} />
              ))}
            </Bar>
          </BarChart>
        </ResponsiveContainer>
      </div>
      <p className="text-center text-[11px] text-muted-foreground">
        {pctMeta !== null
          ? `${pctMeta}% de la meta alcanzado${pctMeta >= 100 ? ' — ¡meta superada!' : ''}`
          : 'Todavía no definiste una meta de evangelismo para este período.'}
      </p>
    </div>
  );
}
