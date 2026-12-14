import { supabase } from "@/integrations/supabase/client";

export type EventoPublico = {
  titulo: string;
  descricao: string | null;
  data: string;
  horario: string | null;
  imagem_url: string | null;
  imagem_largura?: number | null;
  imagem_altura?: number | null;
};

/**
 * Proximo evento em destaque da empresa. Usa a funcao com o tamanho do flyer; se ela ainda nao
 * existir neste banco, cai na anterior (sem tamanho).
 */
export async function fetchProximoEvento(slug: string): Promise<EventoPublico | null> {
  const nova = await (
    supabase.rpc as unknown as (
      fn: string,
      args: { _slug: string },
    ) => PromiseLike<{ data: EventoPublico[] | null; error: unknown }>
  )("evento_destaque_do_tenant", { _slug: slug });
  if (!nova.error) return nova.data?.[0] ?? null;
  const { data, error } = await supabase.rpc("proximo_evento_do_tenant", { _slug: slug });
  if (error) throw error;
  return ((Array.isArray(data) ? data[0] : null) as EventoPublico | null) ?? null;
}

/**
 * Link de ingresso do evento: primeira URL https na descricao (ex.: Shotgun). Quando existe, o
 * atalho do Link Hub leva direto para ela; sem URL, segue para a pagina de reservas.
 */
export function ingressoDoEvento(descricao: string | null | undefined): string | null {
  const m = descricao?.match(/https:\/\/[^\s<>"')]+/i);
  return m ? m[0].replace(/[.,;:!?]+$/, "") : null;
}
