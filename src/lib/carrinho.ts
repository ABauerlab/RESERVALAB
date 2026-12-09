import { useCallback, useEffect, useState } from "react";

import { formatPreco } from "@/lib/cardapio";

/**
 * Pedido simples do modo catalogo: junta varios itens e vira uma unica mensagem de WhatsApp.
 * Sem pagamento nem estoque. Fica so no aparelho do cliente (localStorage), por empresa.
 */
export type ItemPedido = {
  id: string;
  nome: string;
  preco_centavos: number | null;
  qtd: number;
};

export const QTD_MAX = 99;

export function adicionarAoPedido(
  pedido: ItemPedido[],
  item: Omit<ItemPedido, "qtd">,
  qtd = 1,
): ItemPedido[] {
  const existente = pedido.find((p) => p.id === item.id);
  if (!existente) return [...pedido, { ...item, qtd: Math.min(QTD_MAX, Math.max(1, qtd)) }];
  return pedido.map((p) =>
    p.id === item.id ? { ...p, ...item, qtd: Math.min(QTD_MAX, p.qtd + qtd) } : p,
  );
}

/** Soma `delta` a quantidade; zero ou menos remove o item. */
export function alterarQtd(pedido: ItemPedido[], id: string, delta: number): ItemPedido[] {
  return pedido
    .map((p) => (p.id === id ? { ...p, qtd: Math.min(QTD_MAX, p.qtd + delta) } : p))
    .filter((p) => p.qtd > 0);
}

export function totalItens(pedido: ItemPedido[]): number {
  return pedido.reduce((n, p) => n + p.qtd, 0);
}

/** Total em centavos, ou null quando algum item esta sem preco (valor a combinar). */
export function totalCentavos(pedido: ItemPedido[]): number | null {
  if (pedido.length === 0 || pedido.some((p) => p.preco_centavos == null)) return null;
  return pedido.reduce((n, p) => n + p.qtd * (p.preco_centavos ?? 0), 0);
}

export function mensagemPedido(casa: string, pedido: ItemPedido[]): string {
  const linhas = pedido.map((p) => {
    const preco = formatPreco(p.preco_centavos);
    return `• ${p.qtd}x ${p.nome}${preco ? ` (${preco} cada)` : ""}`;
  });
  const total = totalCentavos(pedido);
  const fim = total != null ? [`\nTotal: ${formatPreco(total)}`] : [];
  return [
    `Olá, ${casa}! Gostaria de fazer um pedido:\n`,
    ...linhas,
    ...fim,
    "\nPode me ajudar?",
  ].join("\n");
}

export function linkWhatsAppPedidoCompleto(
  whatsapp: string,
  casa: string,
  pedido: ItemPedido[],
): string {
  return `https://wa.me/${whatsapp.replace(/\D/g, "")}?text=${encodeURIComponent(mensagemPedido(casa, pedido))}`;
}

function ler(chave: string): ItemPedido[] {
  try {
    const bruto = JSON.parse(localStorage.getItem(chave) ?? "[]");
    if (!Array.isArray(bruto)) return [];
    return bruto
      .filter(
        (p): p is ItemPedido =>
          !!p && typeof p.id === "string" && typeof p.nome === "string" && Number(p.qtd) > 0,
      )
      .map((p) => ({
        id: p.id,
        nome: p.nome,
        preco_centavos: typeof p.preco_centavos === "number" ? p.preco_centavos : null,
        qtd: Math.min(QTD_MAX, Math.floor(Number(p.qtd))),
      }));
  } catch {
    return [];
  }
}

export function usePedido(slug: string) {
  const chave = `teggly:pedido:${slug}`;
  const [pedido, setPedido] = useState<ItemPedido[]>([]);
  useEffect(() => setPedido(ler(chave)), [chave]);

  const atualizar = useCallback(
    (fn: (atual: ItemPedido[]) => ItemPedido[]) => {
      setPedido((atual) => {
        const novo = fn(atual);
        try {
          localStorage.setItem(chave, JSON.stringify(novo));
        } catch {
          /* armazenamento indisponivel: o pedido vale so nesta visita */
        }
        return novo;
      });
    },
    [chave],
  );
  return { pedido, atualizar };
}
