import type { Database } from "@/integrations/supabase/types";

export type Reserva = Database["public"]["Tables"]["reservas"]["Row"];
export type ReservaInsert = Database["public"]["Tables"]["reservas"]["Insert"];
export type ReservaUpdate = Database["public"]["Tables"]["reservas"]["Update"];
export type ReservaTipo = Database["public"]["Enums"]["reserva_tipo"];
export type ReservaStatus = Database["public"]["Enums"]["reserva_status"];
export type ReservaArea = Database["public"]["Enums"]["reserva_area"];

export const TIPO_LABEL: Record<ReservaTipo, string> = {
  mesa: "Reserva de mesa",
  aniversario: "Aniversário",
  evento: "Evento particular",
  casamento: "Casamento",
};

export const TIPO_SHORT: Record<ReservaTipo, string> = {
  mesa: "Mesa",
  aniversario: "Aniversário",
  evento: "Evento",
  casamento: "Casamento",
};

export const STATUS_LABEL: Record<ReservaStatus, string> = {
  pendente: "Pendente",
  confirmada: "Confirmada",
  cancelada: "Cancelada",
  finalizada: "Finalizada",
};

export const STATUS_LIST: ReservaStatus[] = ["pendente", "confirmada", "cancelada", "finalizada"];

export const MOTIVO_CANCELAMENTO_OPCOES = [
  "Cliente desistiu",
  "Cliente não compareceu",
  "Pedido do cliente por telefone/WhatsApp",
  "Indisponibilidade da casa",
  "Outro",
] as const;

export const AREA_LABEL: Record<ReservaArea, string> = {
  salao: "Salão",
  fundos: "Fundos",
  corredor: "Corredor",
  varanda: "Varanda",
  sem_preferencia: "Sem preferência",
  // Valores legados: reservas antigas podem ter sido salvas com estes,
  // mantidos aqui só para exibição, não oferecidos mais no formulário.
  interna: "Interna",
  externa: "Externa",
};

export const AREA_DESCRICAO: Record<"salao" | "fundos" | "corredor" | "varanda", string> = {
  salao: "interna, próxima à música",
  fundos: "interna, próxima à cozinha",
  corredor: "interna, área lateral",
  varanda: "externa, entrada da casa",
};

export const TIPO_CARDS: Array<{
  tipo: ReservaTipo;
  titulo: string;
  descricao: string;
}> = [
  { tipo: "mesa", titulo: "Reservar mesa", descricao: "Almoço, jantar ou um brinde com amigos." },
  {
    tipo: "aniversario",
    titulo: "Aniversário",
    descricao: "Celebre com bolo, comandas e a nossa equipe.",
  },
  {
    tipo: "evento",
    titulo: "Evento particular",
    descricao: "Confraternização, encontro corporativo, comemoração.",
  },
  { tipo: "casamento", titulo: "Casamento", descricao: "Cerimônia e recepção sob medida." },
];

/**
 * Formata telefone de forma flexível:
 * - Se começa com "+", mantém DDI livre e formata o restante em grupos.
 * - Caso contrário, aplica máscara BR (10 ou 11 dígitos).
 */
export function formatTelefone(v: string): string {
  const trimmed = v.trim();
  if (trimmed.startsWith("+")) {
    // Mantém apenas + e dígitos, agrupa: +DD (XXX) XXXXX-XXXX (flexível)
    const digits = trimmed.slice(1).replace(/\D/g, "").slice(0, 15);
    if (digits.length === 0) return "+";
    if (digits.length <= 2) return `+${digits}`;
    if (digits.length <= 4) return `+${digits.slice(0, 2)} ${digits.slice(2)}`;
    if (digits.length <= 8)
      return `+${digits.slice(0, 2)} ${digits.slice(2, 4)} ${digits.slice(4)}`;
    // Ex: +55 11 91234-5678
    return `+${digits.slice(0, 2)} ${digits.slice(2, 4)} ${digits.slice(4, 9)}-${digits.slice(9)}`;
  }
  const d = trimmed.replace(/\D/g, "").slice(0, 11);
  if (d.length <= 2) return d;
  if (d.length <= 6) return `(${d.slice(0, 2)}) ${d.slice(2)}`;
  if (d.length <= 10) return `(${d.slice(0, 2)}) ${d.slice(2, 6)}-${d.slice(6)}`;
  return `(${d.slice(0, 2)}) ${d.slice(2, 7)}-${d.slice(7)}`;
}

/**
 * Valida telefone para contato por WhatsApp.
 * - Internacional (começa com "+"): 8 a 15 dígitos (E.164).
 * - BR: DDD válido (11 a 99) + celular de 9 dígitos começando em 9 (11 dígitos no total).
 * Rejeita sequências repetidas (ex: 99999999999). Não garante que o número tenha WhatsApp.
 */
export function telefoneValido(v: string): boolean {
  const trimmed = v.trim();
  const d = trimmed.replace(/\D/g, "");
  if (/^(\d)\1+$/.test(d)) return false;
  if (trimmed.startsWith("+")) return d.length >= 8 && d.length <= 15;
  return /^[1-9][1-9]9\d{8}$/.test(d);
}

/** Retorna telefone somente-dígitos incluindo DDI (default 55 se não informado). */
export function telefoneToWhatsApp(v: string): string {
  const trimmed = v.trim();
  if (trimmed.startsWith("+")) return trimmed.slice(1).replace(/\D/g, "");
  const d = trimmed.replace(/\D/g, "");
  if (d.length === 0) return "";
  // Assume BR se sem DDI
  return d.startsWith("55") ? d : `55${d}`;
}

export function formatData(iso?: string | null): string {
  if (!iso) return "—";
  const [y, m, d] = iso.split("-");
  return `${d}/${m}/${y}`;
}

export function formatHorario(v?: string | null): string {
  if (!v) return "—";
  return v.slice(0, 5);
}

/* ---------- Horários de funcionamento ---------- */

function slots(inicio: string, fim: string, stepMin = 30): string[] {
  const toMin = (h: string) => Number(h.slice(0, 2)) * 60 + Number(h.slice(3, 5));
  const out: string[] = [];
  for (let m = toMin(inicio); m <= toMin(fim); m += stepMin) {
    out.push(`${String(Math.floor(m / 60)).padStart(2, "0")}:${String(m % 60).padStart(2, "0")}`);
  }
  return out;
}

/**
 * Verdadeiro se o horário cai numa faixa bloqueada da data (bloqueio com hora de início e/fim, ex.:
 * intervalo entre o almoço e o bar). Bloqueio de dia inteiro não entra aqui: a tela trata à parte.
 */
export function faixaBloqueada(
  bloqueios: { data: string; hora_inicio?: string | null; hora_fim?: string | null }[],
  dataIso: string,
  horario: string,
): boolean {
  return bloqueios.some((b) => {
    if (b.data !== dataIso) return false;
    if (!b.hora_inicio && !b.hora_fim) return false;
    const ini = (b.hora_inicio ?? "00:00").slice(0, 5);
    const fim = (b.hora_fim ?? "23:59").slice(0, 5);
    return horario >= ini && horario <= fim;
  });
}

/**
 * Corte configurável por empresa do último horário aceito (seg-sex / sáb-dom).
 * `sabado`, quando preenchido, vale só para sábados e substitui `fimDeSemana` nesse dia, inclusive
 * para estender a janela além das 17h.
 */
export type HorarioLimites = {
  semana?: string | null;
  fimDeSemana?: string | null;
  sabado?: string | null;
};

/**
 * Abertura para reservas de mesa e aniversário: seg-sex 11h, sáb/dom/feriado 12h.
 * Espelha `public.reserva_abertura()` no banco (mesma regra nos dois lados).
 */
export const ABERTURA_SEMANA = "11:00";
export const ABERTURA_FIM_DE_SEMANA = "12:00";

/**
 * Horários oferecidos ao cliente para uma data (YYYY-MM-DD) em reservas de mesa e aniversário.
 * Padrão: seg–sex 11h–15h, sáb–dom 12h–17h, sempre limitado ao horário-limite cadastrado.
 *
 * A lista NUNCA passa do horário-limite do dia, qualquer que seja a quantidade de pessoas: o
 * servidor (`criar_reserva`) recusa mesa/aniversário fora dessa janela, então oferecer outro
 * horário só levaria o cliente a escolher e tomar erro depois. Fora do expediente só existe
 * evento, que não escolhe horário no formulário. `quantidade` fica na assinatura por
 * compatibilidade e não altera a janela.
 *
 * `limites` permite que cada empresa antecipe o corte (ex.: parar de aceitar reservas 1-2h antes
 * do fechamento).
 *
 * `feriado` faz a data ser tratada como fim de semana (mesma janela e mesmo horário-limite),
 * independente do dia da semana em que ela realmente cai.
 *
 * `limiteEspecial` é o horário-limite cadastrado para essa data específica (tabela
 * `horarios_especiais`, ex.: sexta com bar à noite). Quando existe, substitui o limite normal do
 * dia, inclusive o de sábado, e pode passar das 17h.
 */
export function horariosDisponiveis(
  dataIso: string,
  _quantidade: number,
  limites?: HorarioLimites,
  feriado?: boolean,
  limiteEspecial?: string | null,
): string[] {
  if (!dataIso) return [];
  const [y, m, d] = dataIso.split("-").map(Number);
  const dia = new Date(y!, (m ?? 1) - 1, d!).getDay(); // 0=dom, 6=sáb
  const fimDeSemana = feriado || dia === 0 || dia === 6;
  const abertura = fimDeSemana ? ABERTURA_FIM_DE_SEMANA : ABERTURA_SEMANA;

  const especial = limiteEspecial?.slice(0, 5);
  if (especial) return slots(abertura, especial);
  const limiteSabado = dia === 6 ? limites?.sabado?.slice(0, 5) : undefined;
  if (limiteSabado) return slots(abertura, limiteSabado);
  const limite = (fimDeSemana ? limites?.fimDeSemana : limites?.semana)?.slice(0, 5);
  return slots(abertura, limite || (fimDeSemana ? "17:00" : "15:00"));
}
