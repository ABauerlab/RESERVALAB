import { describe, expect, it } from "vitest";
import { ingressoDoEvento } from "@/lib/eventos";

describe("ingressoDoEvento", () => {
  it("pega o link do Shotgun na descricao", () => {
    const d =
      "Das 14h as 22h.\nIngressos: https://shotgun.live/pt-br/events/pagode-da-iracema-mais-amor-seu-natal-e-aqui\nCozinha: espeto.";
    expect(ingressoDoEvento(d)).toBe(
      "https://shotgun.live/pt-br/events/pagode-da-iracema-mais-amor-seu-natal-e-aqui",
    );
  });
  it("ignora pontuacao final e descricao sem link", () => {
    expect(ingressoDoEvento("Veja https://x.com/a.")).toBe("https://x.com/a");
    expect(ingressoDoEvento(null)).toBeNull();
    expect(ingressoDoEvento("Sem link aqui")).toBeNull();
  });
});
