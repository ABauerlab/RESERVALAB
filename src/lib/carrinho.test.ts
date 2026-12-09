import { describe, expect, it } from "vitest";

import {
  adicionarAoPedido,
  alterarQtd,
  linkWhatsAppPedidoCompleto,
  mensagemPedido,
  totalCentavos,
} from "@/lib/carrinho";

const bolo = { id: "a", nome: "Bolo de Paçoca", preco_centavos: 1200 };
const morango = { id: "b", nome: "Morango do Amor", preco_centavos: null };

describe("pedido do catalogo", () => {
  it("soma quantidades do mesmo item e remove ao zerar", () => {
    let p = adicionarAoPedido([], bolo, 2);
    p = adicionarAoPedido(p, bolo);
    expect(p).toEqual([{ ...bolo, qtd: 3 }]);
    expect(alterarQtd(p, "a", -3)).toEqual([]);
  });
  it("total so existe quando todos tem preco", () => {
    expect(totalCentavos(adicionarAoPedido([], bolo, 2))).toBe(2400);
    expect(totalCentavos(adicionarAoPedido(adicionarAoPedido([], bolo), morango))).toBeNull();
  });
  it("monta uma unica mensagem com todos os itens", () => {
    const p = adicionarAoPedido(adicionarAoPedido([], morango, 2), bolo);
    const msg = mensagemPedido("Alê Doces", p);
    expect(msg).toContain("• 2x Morango do Amor");
    expect(msg).toContain("• 1x Bolo de Paçoca (R$");
    expect(msg).not.toContain("Total");
    const url = new URL(linkWhatsAppPedidoCompleto("5531975147591", "Alê Doces", p));
    expect(url.pathname).toBe("/5531975147591");
    expect(url.searchParams.get("text")).toBe(msg);
  });
});
