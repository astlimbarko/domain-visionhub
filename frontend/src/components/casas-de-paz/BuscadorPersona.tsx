import { useId, useRef, useState } from 'react';
import { Popover, PopoverAnchor, PopoverContent } from '@/components/ui/popover';
import { Search } from 'lucide-react';
import { Input } from '@/components/ui/input';
import { useBuscarPersonas } from '@/hooks/useCasasDePaz';
import type { PersonaBusqueda } from '@/types/casas-de-paz.types';
import { AZUL, MORADO, TEAL } from '@/components/dashboard/DashboardUI';
import { COLOR_ESTADO_SSVA } from '@/components/shared/EdadEstadoBadges';
import { clasificarEdad, RANGO_EDAD_LABEL_PERSONA } from '@/utils/edad';

interface Props {
  iglesiaId: string | undefined;
  onSeleccionar: (persona: PersonaBusqueda) => void;
  excluirIds?: string[];
  /** Q-MR-12 (2026-08-15): si se pasa, prioriza miembros de esta Casa de Paz
   * antes de caer a toda la iglesia (ver buscarPersonas en
   * casas-de-paz.service.ts). Opcional -- sin esto, busca en toda la
   * iglesia directamente, como antes (cargos de Red/Departamento). */
  cdpId?: string;
}

/** Segunda línea de cada resultado: estado SSVA + edad por clasificación +
 * Casa de Paz + teléfono, cada uno con su color de la paleta compartida
 * (pedido explícito del owner) -- solo se muestra lo que la persona tenga. */
function DetalleResultado({ p }: { p: PersonaBusqueda }) {
  const partes: { texto: string; color: string }[] = [];
  if (p.estado_sigla) partes.push({ texto: p.estado_sigla, color: COLOR_ESTADO_SSVA[p.estado_sigla] ?? AZUL });
  if (p.edad !== null && p.edad !== undefined) {
    partes.push({ texto: RANGO_EDAD_LABEL_PERSONA[clasificarEdad(p.edad)], color: AZUL });
  }
  if (p.casa_de_paz_nombre) partes.push({ texto: p.casa_de_paz_nombre, color: MORADO });
  if (p.telefono) partes.push({ texto: p.telefono, color: TEAL });

  if (partes.length === 0) return null;

  return (
    <span className="flex flex-wrap items-center gap-x-1.5 text-[11px]">
      {partes.map((parte, i) => (
        <span key={i} className="flex items-center gap-1.5">
          {i > 0 && <span className="text-muted-foreground/40">·</span>}
          <span className="font-medium" style={{ color: parte.color }}>
            {parte.texto}
          </span>
        </span>
      ))}
    </span>
  );
}

export function BuscadorPersona({ iglesiaId, onSeleccionar, excluirIds = [], cdpId }: Props) {
  const [texto, setTexto] = useState('');
  const [abierto, setAbierto] = useState(false);
  const anclaRef = useRef<HTMLDivElement>(null);
  const entradaRef = useRef<HTMLInputElement>(null);
  const resultadosRef = useRef<HTMLDivElement>(null);
  const resultadosId = useId();
  const { data: resultados = [], isFetching } = useBuscarPersonas(iglesiaId, texto, undefined, cdpId);
  const filtrados = resultados.filter((p) => !excluirIds.includes(p.id));
  const mostrarDropdown = abierto && texto.trim().length >= 2;

  return (
    <Popover open={mostrarDropdown} onOpenChange={setAbierto}>
      <PopoverAnchor asChild>
      <div className="relative" ref={anclaRef}>
        <Search className="pointer-events-none absolute top-1/2 left-2.5 h-4 w-4 -translate-y-1/2 text-muted-foreground" />
        <Input
          className="pl-8"
          ref={entradaRef}
          role="combobox"
          aria-label="Buscar persona por nombre o apellido"
          aria-expanded={mostrarDropdown}
          aria-haspopup="dialog"
          aria-controls={mostrarDropdown ? resultadosId : undefined}
          onKeyDown={(event) => {
            if (event.key !== "ArrowDown" || !mostrarDropdown) return;
            const primero = resultadosRef.current?.querySelector<HTMLButtonElement>("button");
            if (!primero) return;
            event.preventDefault();
            primero.focus();
          }}
          placeholder="Buscar persona por nombre o apellido..."
          value={texto}
          onChange={(e) => { setTexto(e.target.value); setAbierto(true); }}
          onFocus={() => setAbierto(true)}
          autoComplete="off"
        />
      </div>
      </PopoverAnchor>
      <PopoverContent id={resultadosId} ref={resultadosRef} align="start" sideOffset={4} collisionPadding={8}
        aria-label="Resultados de personas"
        className="z-[70] max-h-[min(18rem,var(--radix-popover-content-available-height))] w-[var(--radix-popover-trigger-width)] overflow-y-auto overscroll-contain bg-popover p-1.5"
        onOpenAutoFocus={(event) => event.preventDefault()}
        onCloseAutoFocus={(event) => event.preventDefault()}
        onInteractOutside={(event) => {
          if (event.target instanceof Node && anclaRef.current?.contains(event.target)) event.preventDefault();
        }}
        onKeyDown={(event) => {
          if (event.key === "Escape") {
            event.stopPropagation();
            entradaRef.current?.focus();
            setAbierto(false);
          } else if (event.key === "ArrowDown" || event.key === "ArrowUp") {
            const botones = Array.from(resultadosRef.current?.querySelectorAll<HTMLButtonElement>("button") ?? []);
            const indice = botones.findIndex((boton) => boton === document.activeElement);
            if (indice < 0) return;
            event.preventDefault();
            if (event.key === "ArrowUp" && indice === 0) entradaRef.current?.focus();
            else botones[indice + (event.key === "ArrowDown" ? 1 : -1)]?.focus();
          }
        }}>
          {isFetching && <p className="px-2 py-1 text-sm text-muted-foreground">Buscando...</p>}
          {!isFetching && filtrados.length === 0 && (
            <p className="px-2 py-1 text-sm text-muted-foreground">Sin resultados.</p>
          )}
          {filtrados.map((p) => (
            <button
              key={p.id}
              type="button"
              onClick={() => {
                onSeleccionar(p);
                setTexto('');
                setAbierto(false);
              }}
              className="flex w-full flex-col gap-0.5 rounded-md px-2 py-1.5 text-left text-sm hover:bg-accent hover:text-accent-foreground"
            >
              <span>{p.nombre_completo}</span>
              <DetalleResultado p={p} />
            </button>
          ))}
      </PopoverContent>
    </Popover>
  );
}
