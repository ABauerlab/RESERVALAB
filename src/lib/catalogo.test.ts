import { describe, expect, it } from "vitest";

import { linkWhatsAppPedido } from "@/lib/cardapio";
import { loginParaEmail } from "@/lib/validators";

describe("loginParaEmail", () => {
  it("mantem e-mail", () => {
    expect(loginParaEmail("  Voce@Empresa.com ")).toBe("voce@empresa.com");
  });
  it("converte celular com mascara, DDI ou so digitos", () => {
    const esperado = "31975147591@tel.teggly.com.br";
    expect(loginParaEmail("31975147591")).toBe(esperado);
    expect(loginParaEmail("(31) 97514-7591")).toBe(esperado);
    expect(loginParaEmail("+55 31 97514-7591")).toBe(esperado);
  });
});

describe("linkWhatsAppPedido", () => {
  it("monta mensagem do item sem preco quando oculto", () => {
    const url = new URL(
      linkWhatsAppPedido("+55 31 97514-7591", "Alê Doces", { nome: "Bolo de Paçoca" }),
    );
    expect(url.pathname).toBe("/5531975147591");
    expect(url.searchParams.get("text")).toBe(
      "Olá, Alê Doces! Vi o *Bolo de Paçoca* no seu catálogo e gostaria de fazer um pedido. Pode me ajudar?",
    );
  });
  it("inclui preco quando existe e tem mensagem geral sem item", () => {
    const comPreco = new URL(
      linkWhatsAppPedido("5531975147591", "Alê Doces", {
        nome: "Morango do Amor",
        preco_centavos: 1500,
      }),
    );
    expect(comPreco.searchParams.get("text")).toContain("(R$");
    const geral = new URL(linkWhatsAppPedido("5531975147591", "Alê Doces"));
    expect(geral.searchParams.get("text")).toContain("Vi o seu catálogo");
  });
});
