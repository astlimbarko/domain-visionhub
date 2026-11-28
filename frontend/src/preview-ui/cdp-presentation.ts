/** Visual family only. Never use this helper to grant actions or routes. */
export function usaDisenoCasaDePaz(rol: string | null | undefined) {
  return rol === 'LIDER_CDP' || rol === 'SUBLIDER_CDP';
}
