-- Pagode da Iracema (Seu Natal e aqui), sexta 25/12/2026: base de conhecimento, agenda,
-- evento em destaque e link no hub (link da bio). Pagode em pe, sem reserva de mesa.

DO $mig$
DECLARE
  b text;
  p_fechada int;
  p_samba int;
  tid uuid;
BEGIN
  SELECT id INTO tid FROM public.tenants WHERE slug = 'iracema';
  SELECT conteudo INTO b FROM public.ia_base_conhecimento WHERE tenant_slug = 'iracema';

  p_fechada := position('## Casa fechada até 03/01/2027' in b);
  p_samba := position('## Samba fixo aos sábados em 2027' in b);
  IF p_fechada = 0 OR p_samba = 0 OR p_samba < p_fechada THEN
    RAISE EXCEPTION 'blocos de agenda nao encontrados';
  END IF;

  b := substring(b FROM 1 FOR p_fechada - 1)
    || $c$## Sexta 25/12/2026 - Pagode da Iracema (Seu Natal é aqui)
Das 14h às 22h, com Banda + Amor e DJ Tutu (o DJ começa tocando). A casa abre só para o pagode: NÃO tem almoço. Pagode em pé, SEM reserva de mesa: nunca envie link de reservas nem ofereça mesa nesse dia. Ingresso antecipado pelo Shotgun, com lote que sobe conforme vende (quanto antes, mais barato): https://shotgun.live/pt-br/events/pagode-da-iracema-mais-amor-seu-natal-e-aqui . Rodada dupla de Heineken e Amstel lata 350, das 14h às 16h. Cozinha: somente espeto.
Aniversariante no pagode: aniversariante off; +10 nomes na lista amiga, off até as 15h30; +2 Xeque-Mates para o aniversariante; 20% de desconto no ingresso para os convidados. Para o desconto, peça o nome completo do aniversariante e chame a ferramenta "Avisar dono: pedido do pagode 25/12" (a equipe cria o cupom). Não invente preço de ingresso nem valor de lote.
Qualquer pedido ligado ao pagode que você não consiga resolver com esta base (dúvida sem resposta, cupom, aniversário) também vai pela ferramenta "Avisar dono: pedido do pagode 25/12", e você diz que a equipe retorna.

## Casa fechada até 03/01/2027 (pausa de fim de ano)
FECHADOS em 24/12/2026 e de 26/12/2026 a 03/01/2027: sem atendimento, almoço nem reserva nesses dias. A única exceção é o Pagode da Iracema em 25/12 (só pagode, sem almoço). A casa volta na segunda 04/01/2027, com almoço das 11h às 15h (prato do dia: parmegiana de frango, arroz branco e batata chips).

$c$
    || substring(b FROM p_samba);

  UPDATE public.ia_base_conhecimento SET conteudo = b WHERE tenant_slug = 'iracema';

  -- 25/12 continua sem reservas no sistema, agora pelo motivo certo.
  UPDATE public.agenda_bloqueios
     SET motivo = 'Pagode da Iracema: evento em pé, sem reserva de mesa'
   WHERE tenant_id = tid AND data = '2026-12-25' AND hora_inicio IS NULL;

  INSERT INTO public.eventos_destaque (tenant_id, titulo, descricao, data, horario)
  SELECT tid, 'Pagode da Iracema (Seu Natal é aqui)',
         E'Das 14h às 22h, com Banda + Amor e DJ Tutu. Pagode em pé, sem reserva de mesa.\nIngressos: https://shotgun.live/pt-br/events/pagode-da-iracema-mais-amor-seu-natal-e-aqui\nRodada dupla de Heineken e Amstel lata 350, das 14h às 16h. Cozinha: somente espeto.',
         '2026-12-25', '14:00'
  WHERE NOT EXISTS (SELECT 1 FROM public.eventos_destaque WHERE tenant_id = tid AND data = '2026-12-25');

  -- Hub (link da bio): Pagode do Natal no topo dos eventos; links de eventos ja passados saem do ar.
  UPDATE public.hub_links SET ativo = false
   WHERE tenant_id = tid AND url IN (
     'https://shotgun.live/en/events/pagode-do-sonic-iracema-28-11',
     'https://shotgun.live/en/events/roda-da-boua-iracema-20-11-14-h');
  INSERT INTO public.hub_links (tenant_id, titulo, url, icone, ordem, ativo, destaque)
  SELECT tid, 'Pagode da Iracema - Seu Natal é aqui - 25/12',
         'https://shotgun.live/pt-br/events/pagode-da-iracema-mais-amor-seu-natal-e-aqui',
         'eventos', 2, true, true
  WHERE NOT EXISTS (SELECT 1 FROM public.hub_links WHERE tenant_id = tid
    AND url = 'https://shotgun.live/pt-br/events/pagode-da-iracema-mais-amor-seu-natal-e-aqui');
END
$mig$;
