import type { CSSProperties, ReactNode } from 'react';
import { withBasePath } from '@/utils/base-path';
import '@/preview-ui/mobile-cdp/perfil-cdp.css';

export function BannerPerfil({ titulo, emblema, color, etiqueta, contexto }: {
  titulo: string;
  emblema: string;
  color?: string | null;
  etiqueta: ReactNode;
  contexto?: ReactNode;
}) {
  return (
    <header className="cdp-perfil-hero" style={color ? { '--cdp-perfil-red': color } as CSSProperties : undefined}>
      <div className="cdp-perfil-identidad">
        <img src={withBasePath(emblema)} alt="" width={52} height={52} />
        <div>
          <p>{etiqueta}</p>
          <h1>{titulo}</h1>
        </div>
      </div>
      {contexto && <div className="cdp-perfil-contexto">{contexto}</div>}
    </header>
  );
}
