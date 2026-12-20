-- Base da Iracema: a IA sabe avisar quem perguntar do Pagode da Iracema (25/12, cancelado)
-- e orienta quem quiser ir/reservar entre 24/12 e 03/01 (casa fechada, volta 04/01).
-- Idempotente. Remover o bloco do pagode depois de 25/12.

DO $mig$
DECLARE
  b text;
  p_fechada int;
BEGIN
  SELECT conteudo INTO b FROM public.ia_base_conhecimento WHERE tenant_slug = 'iracema';
  p_fechada := position('## Casa fechada até 03/01/2027' in b);
  IF p_fechada = 0 THEN
    RAISE EXCEPTION 'bloco Casa fechada nao encontrado';
  END IF;
  IF position('## Pagode da Iracema de 25/12/2026 - CANCELADO' in b) > 0 THEN
    RETURN;
  END IF;

  b := substring(b FROM 1 FOR p_fechada - 1)
    || $c$## Pagode da Iracema de 25/12/2026 - CANCELADO
O Pagode da Iracema (Seu Natal é aqui) de 25/12/2026 FOI CANCELADO e não vai acontecer. Se a pessoa perguntar do pagode, de ingresso, lista, aniversário no pagode ou de qualquer atração desse dia, avise com gentileza e logo no começo da resposta que o evento foi cancelado e que a casa está fechada de 24/12 a 03/01, voltando segunda 04/01/2027. Não envie link de ingresso nem de reserva para 25/12. Não invente regra de reembolso, prazo ou valor: para quem já comprou ingresso, diga que a casa precisa confirmar a devolução e que a equipe retorna (no WhatsApp, chame "Avisar equipe (pedido que o sistema nao resolve)" com nome e contato; no Instagram, peça um telefone para a equipe retornar). Depois, se fizer sentido, ofereça reservar para a volta, a partir de 04/01.

$c$
    || substring(b FROM p_fechada);

  UPDATE public.ia_base_conhecimento SET conteudo = b WHERE tenant_slug = 'iracema';
END
$mig$;
