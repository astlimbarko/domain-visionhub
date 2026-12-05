import { withBasePath } from '@/utils/base-path';

export function EmblemaRed({ nombre, tamano = 38 }: { nombre: string; tamano?: number }) {
  return (
    <div className="cdp-perfil-red">
      <img src={withBasePath('/mobile-cdp/network-emblem.png')} alt="" width={tamano} height={tamano} />
      <div>
        <small>Red</small>
        <strong>{nombre}</strong>
        <svg viewBox="0 0 120 16" preserveAspectRatio="none" aria-hidden="true">
          <path d="M2 8 Q12 -2 22 8 T42 8 T62 8 T82 8 T102 8 T118 8"
            fill="none" stroke="currentColor" strokeWidth="2.5" strokeLinecap="round" />
        </svg>
      </div>
    </div>
  );
}
