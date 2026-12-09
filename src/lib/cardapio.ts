import { supabase } from "@/integrations/supabase/client";

/**
 * Cardapio digital (F9). Sem delivery, carrinho ou pagamento: so categorias, itens e precos
 * publicados. A leitura publica passa pela funcao `cardapio_do_tenant` (por slug, so se publicado);
 * as tabelas so sao acessiveis ao admin da empresa. Toda consulta do admin mantem `tenant_id`.
 */

export type ItemCardapio = {
  id: string;
  nome: string;
  descricao: string | null;
  preco_centavos: number | null;
  imagem_url: string | null;
  /** Item em evidencia (prato da casa). Ausente em respostas antigas. */
  destaque?: boolean;
};

export type CategoriaCardapio = {
  id: string;
  nome: string;
  descricao: string | null;
  itens: ItemCardapio[];
};

export type CardapioPublico = {
  nome: string;
  /** Layout escolhido (lista, cards, galeria, compacto). Ausente/nulo: o sistema sugere. */
  layout?: string | null;
  /** Vitrine: em vez de "Reservar mesa", cada item leva ao WhatsApp da casa. */
  modo_catalogo?: boolean;
  /** WhatsApp (so digitos, com DDI) da casa. So vem preenchido no modo catalogo. */
  whatsapp?: string | null;
  mostrar_precos?: boolean;
  categorias: CategoriaCardapio[];
};

/** Linhas das tabelas, como o admin as le. */
export type CategoriaRow = {
  id: string;
  tenant_id: string;
  nome: string;
  descricao: string | null;
  ordem: number;
  ativo: boolean;
};
export type ItemRow = {
  id: string;
  tenant_id: string;
  categoria_id: string;
  nome: string;
  descricao: string | null;
  preco_centavos: number | null;
  imagem_url: string | null;
  ordem: number;
  ativo: boolean;
  destaque?: boolean;
};
export type PerfilRow = {
  tenant_id: string;
  instagram: string | null;
  cardapio_publicado: boolean;
  hub_publicado: boolean;
  marca_ativa?: boolean;
  hub_descricao?: string | null;
  hub_banner_url?: string | null;
  hub_banner_ativo?: boolean;
  hub_mostrar_cardapio?: boolean;
  hub_selo?: string | null;
  hub_mapa_url?: string | null;
  cardapio_layout?: string | null;
  catalogo_mostrar_precos?: boolean;
};

// As tabelas novas ainda nao estao em `types.ts` (arquivo gerado). Cliente sem tipos de tabela,
// restrito a este modulo.
type Resultado<T> = PromiseLike<{ data: T | null; error: { message: string } | null }>;
type Consulta<T> = Resultado<T> & {
  select(cols?: string): Consulta<T>;
  insert(v: Record<string, unknown>): Consulta<T>;
  update(v: Record<string, unknown>): Consulta<T>;
  upsert(v: Record<string, unknown>, o?: { onConflict: string }): Consulta<T>;
  delete(): Consulta<T>;
  eq(col: string, v: unknown): Consulta<T>;
  order(col: string, o?: { ascending: boolean }): Consulta<T>;
  maybeSingle(): Resultado<T>;
};
export function tabela<T = unknown>(nome: string): Consulta<T> {
  return (supabase as unknown as { from(n: string): Consulta<T> }).from(nome);
}

export async function fetchCardapioPublico(slug: string): Promise<CardapioPublico | null> {
  const { data, error } = await (
    supabase.rpc as unknown as (
      fn: string,
      args: { _slug: string },
    ) => Resultado<CardapioPublico | null>
  )("cardapio_do_tenant", { _slug: slug });
  if (error) throw new Error(error.message);
  return data ?? null;
}

/**
 * Previa para o admin: monta o mesmo formato da leitura publica a partir das tabelas. Quem nao e
 * admin da empresa recebe vazio (RLS), entao a previa nunca expoe cardapio nao publicado.
 */
export async function fetchCardapioPrevia(
  tenantId: string,
  nome: string,
  catalogo?: { modo_catalogo?: boolean; whatsapp?: string | null },
): Promise<CardapioPublico | null> {
  const [cats, itens, perfil] = await Promise.all([
    fetchCategorias(tenantId),
    fetchItens(tenantId),
    fetchPerfil(tenantId),
  ]);
  if (cats.error || itens.error) throw new Error((cats.error ?? itens.error)!.message);
  const mostrarPrecos = perfil.data?.catalogo_mostrar_precos !== false;
  const categorias = (cats.data ?? [])
    .filter((c) => c.ativo)
    .map((c) => ({
      id: c.id,
      nome: c.nome,
      descricao: c.descricao,
      itens: (itens.data ?? [])
        .filter((i) => i.ativo && i.categoria_id === c.id)
        .map((i) => ({
          id: i.id,
          nome: i.nome,
          descricao: i.descricao,
          preco_centavos: mostrarPrecos ? i.preco_centavos : null,
          imagem_url: i.imagem_url,
          destaque: i.destaque === true,
        })),
    }));
  return categorias.length > 0
    ? {
        nome,
        layout: perfil.data?.cardapio_layout ?? null,
        modo_catalogo: catalogo?.modo_catalogo === true,
        whatsapp: catalogo?.modo_catalogo ? (catalogo.whatsapp ?? null) : null,
        mostrar_precos: mostrarPrecos,
        categorias,
      }
    : null;
}

export function fetchCategorias(tenantId: string) {
  return tabela<CategoriaRow[]>("cardapio_categorias")
    .select("*")
    .eq("tenant_id", tenantId)
    .order("ordem", { ascending: true });
}

export function fetchItens(tenantId: string) {
  return tabela<ItemRow[]>("cardapio_itens")
    .select("*")
    .eq("tenant_id", tenantId)
    .order("ordem", { ascending: true });
}

export function fetchPerfil(tenantId: string) {
  return tabela<PerfilRow>("tenant_perfil").select("*").eq("tenant_id", tenantId).maybeSingle();
}

/** "R$ 45,90". Preco ausente (sob consulta) nao mostra valor. */
export function formatPreco(centavos: number | null | undefined): string | null {
  if (centavos == null) return null;
  return new Intl.NumberFormat("pt-BR", { style: "currency", currency: "BRL" }).format(
    centavos / 100,
  );
}

/** "45,90", "45.90" ou "45" viram centavos. Vazio vira null; invalido vira undefined. */
export function parsePreco(texto: string): number | null | undefined {
  const t = texto.trim().replace(/^R\$\s*/i, "");
  if (!t) return null;
  if (!/^\d{1,7}([.,]\d{1,2})?$/.test(t)) return undefined;
  const [inteiro, frac = ""] = t.replace(",", ".").split(".");
  return Number(inteiro) * 100 + Number(frac.padEnd(2, "0"));
}

/** Texto do campo de preco a partir de centavos ("45,90"). */
export function precoParaCampo(centavos: number | null | undefined): string {
  if (centavos == null) return "";
  return (centavos / 100).toFixed(2).replace(".", ",");
}

/**
 * Troca a posicao de um item com o vizinho e devolve so as linhas cuja `ordem` mudou.
 * Renumera de 0 a n-1 para funcionar mesmo quando todas as ordens eram iguais.
 */
export function reordenar<T extends { id: string; ordem: number }>(
  lista: T[],
  id: string,
  direcao: -1 | 1,
): Array<{ id: string; ordem: number }> {
  const ordenada = [...lista].sort((a, b) => a.ordem - b.ordem);
  const i = ordenada.findIndex((x) => x.id === id);
  const j = i + direcao;
  if (i < 0 || j < 0 || j >= ordenada.length) return [];
  [ordenada[i], ordenada[j]] = [ordenada[j]!, ordenada[i]!];
  return ordenada
    .map((x, idx) => ({ id: x.id, ordem: idx, antes: x.ordem }))
    .filter((x) => x.ordem !== x.antes)
    .map(({ id: xid, ordem }) => ({ id: xid, ordem }));
}

/**
 * Arrastar: move `ativoId` para a posicao de `alvoId` e devolve so as linhas cuja `ordem` mudou
 * (renumera de 0 a n-1). Id desconhecido ou o mesmo id: nada muda.
 */
export function moverPara<T extends { id: string; ordem: number }>(
  lista: T[],
  ativoId: string,
  alvoId: string,
): Array<{ id: string; ordem: number }> {
  const ordenada = [...lista].sort((a, b) => a.ordem - b.ordem);
  const de = ordenada.findIndex((x) => x.id === ativoId);
  const para = ordenada.findIndex((x) => x.id === alvoId);
  if (de < 0 || para < 0 || de === para) return [];
  const [item] = ordenada.splice(de, 1);
  ordenada.splice(para, 0, item!);
  return ordenada
    .map((x, idx) => ({ id: x.id, ordem: idx, antes: x.ordem }))
    .filter((x) => x.ordem !== x.antes)
    .map(({ id, ordem }) => ({ id, ordem }));
}

/** Categorias sem itens ativos nao aparecem na pagina publica. */
export function categoriasVisiveis(c: CardapioPublico | null): CategoriaCardapio[] {
  return (c?.categorias ?? []).filter((cat) => cat.itens.length > 0);
}

function normalizar(t: string): string {
  return t
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .toLowerCase()
    .trim();
}

/** Busca por nome ou descricao, sem acento e sem diferenciar maiuscula. Categoria sem item some. */
export function filtrarCardapio(
  categorias: CategoriaCardapio[],
  termo: string,
): CategoriaCardapio[] {
  const t = normalizar(termo);
  if (!t) return categorias;
  return categorias
    .map((c) => ({
      ...c,
      itens: c.itens.filter((i) => normalizar(`${i.nome} ${i.descricao ?? ""}`).includes(t)),
    }))
    .filter((c) => c.itens.length > 0);
}

/**
 * Link do WhatsApp da casa com a mensagem pronta do pedido. Sem `item`, e uma conversa geral
 * ("quero ver o catalogo"). O preco so entra na mensagem quando ele aparece para o cliente.
 */
export function linkWhatsAppPedido(
  whatsapp: string,
  casa: string,
  item?: { nome: string; preco_centavos?: number | null },
): string {
  const numero = whatsapp.replace(/\D/g, "");
  const preco = item ? formatPreco(item.preco_centavos) : null;
  const texto = item
    ? `Olá, ${casa}! Vi o *${item.nome}*${preco ? ` (${preco})` : ""} no seu catálogo e gostaria de fazer um pedido. Pode me ajudar?`
    : `Olá, ${casa}! Vi o seu catálogo e gostaria de fazer um pedido. Pode me ajudar?`;
  return `https://wa.me/${numero}?text=${encodeURIComponent(texto)}`;
}
