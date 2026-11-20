import { useEffect, useRef, useState } from 'react';
import { LogoSpinner } from '@/components/ui/logo-spinner';
import { withBasePath } from '@/utils/base-path';

const imagenesDecodificadas = new Set<string>();
const imagenes = new Map<string, Promise<void>>();

function prepararImagen(ruta: string) {
  const existente = imagenes.get(ruta);
  if (existente) return existente;
  const imagen = new Image();
  imagen.src = withBasePath(ruta);
  let limite: ReturnType<typeof setTimeout>;
  const preparada = Promise.race([
    imagen.decode().then(() => { imagenesDecodificadas.add(ruta); }),
    new Promise<void>(resolve => { limite = setTimeout(resolve, 4000); }),
  ]).catch(() => {}).finally(() => {
    clearTimeout(limite);
    if (!imagenesDecodificadas.has(ruta)) imagenes.delete(ruta);
  });
  imagenes.set(ruta, preparada);
  return preparada;
}

export function useCargaInicialCdp(activo: boolean, cargandoDatos: boolean, ...rutas: string[]) {
  const clave = rutas.join('|');
  const [preparadas, setPreparadas] = useState('');
  const entradaLista = useRef(false);
  const imagenesListas = preparadas === clave || rutas.every(ruta => imagenesDecodificadas.has(ruta));
  const cargando = activo && !entradaLista.current && (cargandoDatos || !imagenesListas);

  useEffect(() => {
    if (!activo || imagenesListas) return;
    let vigente = true;
    void Promise.all(clave.split('|').map(prepararImagen)).then(() => {
      if (vigente) setPreparadas(clave);
    });
    return () => { vigente = false; };
  }, [activo, clave, imagenesListas]);

  useEffect(() => {
    if (activo && !cargando) entradaLista.current = true;
  }, [activo, cargando]);

  return cargando;
}

export function CargandoVistaCdp() {
  const [demorada, setDemorada] = useState(false);
  useEffect(() => {
    const timer = setTimeout(() => setDemorada(true), 15000);
    return () => clearTimeout(timer);
  }, []);
  return (
    <div className="cdp-cargando grid min-h-[50dvh] place-items-center">
      {demorada ? (
        <div role="alert" className="flex max-w-sm flex-col items-center gap-3 px-5 text-center">
          <p className="font-semibold">La sección está tardando en cargar</p>
          <p className="text-sm text-muted-foreground">Podés reintentar la carga o volver al inicio.</p>
          <div className="flex flex-wrap justify-center gap-3">
            <button type="button" className="min-h-11 rounded-lg bg-primary px-4 text-primary-foreground"
              onClick={() => window.location.reload()}>Reintentar</button>
            <a className="flex min-h-11 items-center rounded-lg border border-border px-4"
              href={withBasePath('/')}>Ir al inicio</a>
          </div>
        </div>
      ) : <LogoSpinner size={56} />}
    </div>
  );
}
