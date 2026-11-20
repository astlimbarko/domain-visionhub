import { useContext } from 'react';
import { withBasePath } from '@/utils/base-path';
import { AppearanceContext } from '../appearance-context';

const logo = withBasePath('/mobile-cdp/casas-paz-logo-light.png');

export function CasasDePazLogo({ compact = false }: { compact?: boolean }) {
  const dark = useContext(AppearanceContext)?.mode === 'dark';
  const width = compact ? 125 : 150;
  const height = compact ? 50 : 60;
  const imageStyle = { display: 'block', width: '100%', height: '100%' };

  return (
    <span data-cdp-logo style={{ position: 'relative', display: 'block', width, aspectRatio: '5 / 2', maxWidth: '100%' }}>
      <img src={logo} alt="Casas de Paz" width={width} height={height} style={imageStyle} />
      {dark && (
        <img src={logo} alt="" aria-hidden="true" style={{
          ...imageStyle,
          position: 'absolute',
          inset: 0,
          filter: 'brightness(0) invert(1)',
          clipPath: 'polygon(44% 40%, 100% 40%, 100% 66%, 66% 66%, 66% 95%, 44% 95%)',
        }} />
      )}
    </span>
  );
}
