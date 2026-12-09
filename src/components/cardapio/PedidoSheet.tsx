import * as DialogPrimitive from "@radix-ui/react-dialog";
import { Minus, Plus, X } from "lucide-react";

import { IconeWhatsApp } from "@/components/brand/BrandIcons";
import { formatPreco } from "@/lib/cardapio";
import { totalCentavos, type ItemPedido } from "@/lib/carrinho";

/** Folha com o pedido montado: ajusta quantidades e envia tudo numa unica mensagem de WhatsApp. */
export function PedidoSheet({
  aberto,
  onFechar,
  pedido,
  onAlterar,
  onLimpar,
  enviarHref,
}: {
  aberto: boolean;
  onFechar: () => void;
  pedido: ItemPedido[];
  onAlterar: (id: string, delta: number) => void;
  onLimpar: () => void;
  enviarHref: string;
}) {
  const total = totalCentavos(pedido);
  const btn =
    "grid h-9 w-9 place-items-center rounded-full border border-border text-foreground hover:bg-accent focus-visible:outline-none focus-visible:ring-4 focus-visible:ring-ring/30";
  return (
    <DialogPrimitive.Root open={aberto} onOpenChange={(o) => !o && onFechar()}>
      <DialogPrimitive.Portal>
        <DialogPrimitive.Overlay className="fixed inset-0 z-40 bg-slate-900/50 backdrop-blur-[2px]" />
        <DialogPrimitive.Content
          aria-describedby={undefined}
          className="fixed inset-x-0 bottom-0 z-50 mx-auto flex max-h-[88dvh] w-full max-w-lg flex-col overflow-hidden rounded-t-2xl bg-card shadow-xl safe-bottom sm:inset-y-auto sm:top-1/2 sm:bottom-auto sm:-translate-y-1/2 sm:rounded-2xl"
        >
          <div className="flex items-center justify-between border-b border-border px-5 py-4">
            <DialogPrimitive.Title className="text-lg font-extrabold">
              Seu pedido
            </DialogPrimitive.Title>
            <DialogPrimitive.Close
              aria-label="Fechar"
              className="grid h-10 w-10 place-items-center rounded-full hover:bg-accent"
            >
              <X className="h-5 w-5" />
            </DialogPrimitive.Close>
          </div>
          <ul className="flex-1 divide-y divide-border/70 overflow-y-auto px-5">
            {pedido.map((p) => (
              <li key={p.id} className="flex items-center gap-3 py-3">
                <span className="min-w-0 flex-1">
                  <span className="block break-words text-[15px] font-semibold leading-snug">
                    {p.nome}
                  </span>
                  {formatPreco(p.preco_centavos) && (
                    <span className="block text-sm text-muted-foreground tabular-nums">
                      {formatPreco(p.preco_centavos)}
                    </span>
                  )}
                </span>
                <span className="flex items-center gap-2">
                  <button
                    type="button"
                    className={btn}
                    onClick={() => onAlterar(p.id, -1)}
                    aria-label={p.qtd === 1 ? `Remover ${p.nome}` : `Menos um ${p.nome}`}
                  >
                    <Minus className="h-4 w-4" />
                  </button>
                  <span className="w-6 text-center text-[15px] font-bold tabular-nums">
                    {p.qtd}
                  </span>
                  <button
                    type="button"
                    className={btn}
                    onClick={() => onAlterar(p.id, 1)}
                    aria-label={`Mais um ${p.nome}`}
                  >
                    <Plus className="h-4 w-4" />
                  </button>
                </span>
              </li>
            ))}
          </ul>
          <div className="space-y-3 border-t border-border p-4">
            {total != null && (
              <p className="flex justify-between text-base font-bold">
                <span>Total</span>
                <span className="tabular-nums">{formatPreco(total)}</span>
              </p>
            )}
            <a
              href={enviarHref}
              target="_blank"
              rel="noopener noreferrer"
              className="flex h-12 w-full items-center justify-center gap-2 rounded-lg bg-[#1FA855] text-[15px] font-semibold text-white hover:bg-[#188a45]"
            >
              <IconeWhatsApp className="h-5 w-5" /> Enviar pedido pelo WhatsApp
            </a>
            <button
              type="button"
              onClick={() => {
                onLimpar();
                onFechar();
              }}
              className="h-10 w-full text-sm font-medium text-muted-foreground hover:text-foreground"
            >
              Limpar pedido
            </button>
          </div>
        </DialogPrimitive.Content>
      </DialogPrimitive.Portal>
    </DialogPrimitive.Root>
  );
}
