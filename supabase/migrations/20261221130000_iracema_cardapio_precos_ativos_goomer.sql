-- Iracema: cardapio identico ao Goomer (pedido do dono em 21/12/2026).
-- Preco do Filé Oswaldo Aranha igual ao Goomer (R$ 119,00; era R$ 139,90) e reativa os 5 itens
-- que estao ativos no Goomer e estavam inativos no Teggly.
DO $mig$
DECLARE
  t constant uuid := '13bb5e82-5d83-4db6-9fdc-aa0653bc83cc';
  n int;
BEGIN
  UPDATE public.cardapio_itens SET preco_centavos = 11900, updated_at = now()
    WHERE tenant_id = t AND nome = 'Filé Oswaldo Aranha';
  GET DIAGNOSTICS n = ROW_COUNT;
  IF n <> 1 THEN RAISE EXCEPTION 'Oswaldo Aranha nao encontrado'; END IF;

  UPDATE public.cardapio_itens SET ativo = true, updated_at = now()
    WHERE tenant_id = t AND ativo = false
      AND nome IN ('Filé Oswaldo Aranha','Filé de Tilápia Empanado','Flor do Norte','Geraldim','Quintal da Jabu');
  GET DIAGNOSTICS n = ROW_COUNT;
  IF n <> 5 THEN RAISE EXCEPTION 'esperava reativar 5 itens, reativou %', n; END IF;
END
$mig$;
