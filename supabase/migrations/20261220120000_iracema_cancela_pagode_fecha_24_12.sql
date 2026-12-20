-- Pagode da Iracema (25/12/2026) CANCELADO. Casa fechada de 24/12/2026 a 03/01/2027 (volta 04/01/2027).
-- Remove o bloco do pagode da base, ajusta o bloco "Casa fechada", agenda 25/12, evento em destaque e hub.

DO $mig$
DECLARE
  b text;
  p_pagode int;
  p_fechada int;
  p_samba int;
  tid uuid;
BEGIN
  SELECT id INTO tid FROM public.tenants WHERE slug = 'iracema';
  SELECT conteudo INTO b FROM public.ia_base_conhecimento WHERE tenant_slug = 'iracema';

  p_pagode := position('## Sexta 25/12/2026 - Pagode da Iracema' in b);
  p_fechada := position('## Casa fechada até 03/01/2027' in b);
  p_samba := position('## Samba fixo aos sábados em 2027' in b);
  IF p_fechada = 0 OR p_samba = 0 OR p_samba < p_fechada THEN
    RAISE EXCEPTION 'blocos de agenda nao encontrados';
  END IF;

  -- Se o bloco do pagode existir (antes do bloco "Casa fechada"), ele sai junto com o bloco antigo.
  IF p_pagode = 0 OR p_pagode > p_fechada THEN
    p_pagode := p_fechada;
  END IF;

  b := substring(b FROM 1 FOR p_pagode - 1)
    || $c$## Casa fechada até 03/01/2027 (pausa de fim de ano)
FECHADOS de 24/12/2026 a 03/01/2027: sem atendimento, almoço nem reserva nesses dias. A casa volta na segunda 04/01/2027, com almoço das 11h às 15h (prato do dia: parmegiana de frango, arroz branco e batata chips).

$c$
    || substring(b FROM p_samba);

  UPDATE public.ia_base_conhecimento SET conteudo = b WHERE tenant_slug = 'iracema';

  UPDATE public.agenda_bloqueios
     SET motivo = 'Casa fechada: pausa de fim de ano (volta 04/01/2027)'
   WHERE tenant_id = tid AND data = '2026-12-25' AND hora_inicio IS NULL;

  DELETE FROM public.eventos_destaque WHERE tenant_id = tid AND data = '2026-12-25';

  DELETE FROM public.hub_links
   WHERE tenant_id = tid
     AND url = 'https://shotgun.live/pt-br/events/pagode-da-iracema-mais-amor-seu-natal-e-aqui';
END
$mig$;
