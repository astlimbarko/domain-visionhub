import { Box, Paper, Typography } from '@mui/material';

/** MUI surfaces inherit the panel theme instead of forcing a light chart. */
export function DesktopChartSummary({ items }: {
  items: { label: string; value: string; note?: string }[];
}) {
  return (
    <Box component="dl" sx={{ m: 0, display: 'grid', gridTemplateColumns: `repeat(${items.length}, minmax(0, 1fr))`, gap: 2,
      pb: 2.5, mb: 2, borderBottom: '1px solid var(--border)' }}>
      {items.map(item => (
        <Box component="div" key={item.label} sx={{ minWidth: 0 }}>
          <Typography component="dt" sx={{ fontSize: 12, color: 'var(--muted-foreground)' }}>{item.label}</Typography>
          <Typography component="dd" sx={{ m: 0, mt: .5, fontSize: 23, fontWeight: 650,
            lineHeight: 1.2, fontVariantNumeric: 'tabular-nums', color: 'var(--foreground)' }}>{item.value}</Typography>
          {item.note && <Typography component="p" sx={{ mt: .5, mb: 0, fontSize: 11, color: 'var(--muted-foreground)' }}>{item.note}</Typography>}
        </Box>
      ))}
    </Box>
  );
}

export function DesktopChartTooltip({ active, label, items }: {
  active?: boolean; label: string; items: { name: string; value: string }[];
}) {
  if (!active || !items.length) return null;
  return (
    <Paper elevation={0} sx={{ px: 2, py: 1.5, bgcolor: 'var(--card)', color: 'var(--foreground)',
      border: '1px solid var(--border)', borderRadius: 2, boxShadow: '0 8px 24px rgb(3 20 53 / 12%)' }}>
      <Typography sx={{ fontSize: 12, fontWeight: 650, mb: .5 }}>{label}</Typography>
      {items.map(item => <Typography key={item.name} sx={{ fontSize: 12 }}>{item.name}: <strong>{item.value}</strong></Typography>)}
    </Paper>
  );
}
