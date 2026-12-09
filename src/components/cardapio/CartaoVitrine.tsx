import { CakeSlice, Minus, Plus } from "lucide-react";

import { formatPreco, type ItemCardapio } from "@/lib/cardapio";
import { Foto, SeloDestaque } from "./ItemCardapio";

/**
 * Cartao do modo catalogo (vitrine): foto grande (ou area colorida quando ainda nao ha foto), nome,
 * descricao curta e o botao de adicionar ao pedido direto no cartao. Tocar no cartao abre o detalhe.
 */
export function CartaoVitrine({
  item,
  qtd,
  onAbrir,
  onMais,
  onMenos,
  prioridade,
}: {
  item: ItemCardapio;
  qtd: number;
  onAbrir: (id: string) => void;
  onMais: (item: ItemCardapio) => void;
  onMenos: (id: string) => void;
  prioridade?: boolean;
}) {
  const preco = formatPreco(item.preco_centavos);
  return (
    <div className="flex h-full flex-col overflow-hidden rounded-2xl border border-border bg-card shadow-sm transition-shadow hover:shadow-md">
      <button
        type="button"
        onClick={() => onAbrir(item.id)}
        aria-label={`Ver ${item.nome}`}
        className="block text-left focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-ring/30"
      >
        {item.imagem_url ? (
          <Foto src={item.imagem_url} alt="" prioridade={prioridade} proporcao="4 / 3" />
        ) : (
          <span
            aria-hidden="true"
            style={{ aspectRatio: "16 / 9" }}
            className="flex w-full items-center justify-center bg-gradient-to-br from-primary/10 via-primary/5 to-primary/15"
          >
            <CakeSlice className="h-9 w-9 text-primary/40" />
          </span>
        )}
        <span className="block px-3 pt-2.5">
          {item.destaque && (
            <span className="mb-1.5 block">
              <SeloDestaque />
            </span>
          )}
          <span className="block break-words text-[15px] font-bold leading-snug text-foreground">
            {item.nome}
          </span>
          {item.descricao && (
            <span className="mt-1 line-clamp-3 text-[13px] leading-snug text-muted-foreground">
              {item.descricao}
            </span>
          )}
        </span>
      </button>
      <div className="mt-auto flex flex-col gap-2 px-3 pb-3 pt-2.5 min-[480px]:flex-row min-[480px]:items-center min-[480px]:justify-between">
        <span className="text-[15px] font-extrabold tabular-nums text-foreground">
          {preco ?? (
            <span className="text-xs font-semibold text-muted-foreground">Sob consulta</span>
          )}
        </span>
        {qtd > 0 ? (
          <span className="flex items-center justify-between gap-1.5 min-[480px]:justify-end">
            <button
              type="button"
              onClick={() => onMenos(item.id)}
              aria-label={`Menos um ${item.nome}`}
              className="grid h-9 w-9 place-items-center rounded-full border border-border hover:bg-accent"
            >
              <Minus className="h-4 w-4" />
            </button>
            <span className="w-5 text-center text-sm font-bold tabular-nums">{qtd}</span>
            <button
              type="button"
              onClick={() => onMais(item)}
              aria-label={`Mais um ${item.nome}`}
              className="grid h-9 w-9 place-items-center rounded-full bg-primary text-primary-foreground hover:opacity-90"
            >
              <Plus className="h-4 w-4" />
            </button>
          </span>
        ) : (
          <button
            type="button"
            onClick={() => onMais(item)}
            aria-label={`Adicionar ${item.nome} ao pedido`}
            className="inline-flex h-9 w-full items-center justify-center gap-1 rounded-full min-[480px]:w-auto bg-primary px-3 text-[13px] font-semibold text-primary-foreground hover:opacity-90"
          >
            <Plus className="h-4 w-4" /> Adicionar
          </button>
        )}
      </div>
    </div>
  );
}
