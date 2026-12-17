-- Auditoria de 17/12/2026: horários, regra da Simone e pausa do Instagram
-- =======================================================================
-- 1) Horário de abertura no banco (`reserva_abertura`) e trava de "antes da abertura" em
--    criar_reserva, agente_criar_reserva e agente_alterar_reserva. Antes só existia o teto
--    (horário-limite); o formulário também oferecia 8h-23h para grupos acima de 30 pessoas e
--    o servidor recusava, então o cliente escolhia um horário e tomava erro depois.
-- 2) `ia_contexto_ao_vivo` passa a trazer abertura, janela e as datas sem reserva da agenda.
-- 3) Base de conhecimento: o contato da Simone só vale para evento com MAIS de 50 pessoas.
-- 4) Pausa do agente do Instagram (geral e por conversa), no mesmo padrão do WhatsApp.
-- Tudo aditivo e idempotente. As funções existentes são reescritas a partir da definição que
-- está no banco (não de uma cópia), então a migration não desfaz ajustes feitos depois.

SET lock_timeout = '5s';

-- ---------------------------------------------------------------------------
-- 1) Abertura para reservas de mesa e aniversário
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.reserva_abertura(_tenant_id uuid, _data date)
RETURNS time without time zone
LANGUAGE sql STABLE SET search_path TO 'public'
AS $$
  SELECT CASE
    WHEN extract(dow FROM _data) IN (0, 6)
      OR EXISTS (SELECT 1 FROM public.feriados f WHERE f.tenant_id = _tenant_id AND f.data = _data)
    THEN time '12:00'
    ELSE time '11:00'
  END
$$;
GRANT EXECUTE ON FUNCTION public.reserva_abertura(uuid, date) TO anon, authenticated, service_role;

DO $mig$
DECLARE d text;
BEGIN
  -- criar_reserva: mesa/aniversário antes da abertura é recusado (evento não escolhe horário).
  SELECT pg_get_functiondef(p.oid) INTO d FROM pg_proc p
   WHERE p.proname = 'criar_reserva' AND p.pronamespace = 'public'::regnamespace;
  IF d IS NOT NULL AND d NOT LIKE '%reserva_abertura%'
     AND position('  IF fora_do_horario AND _tipo <> ''evento'' THEN' IN d) > 0 THEN
    d := replace(d, '  IF fora_do_horario AND _tipo <> ''evento'' THEN',
$r$  IF _data IS NOT NULL AND _horario IS NOT NULL AND _tipo IN ('mesa', 'aniversario')
     AND _horario < public.reserva_abertura(t.id, _data) THEN
    RAISE EXCEPTION 'FORA_DO_HORARIO: reserva so a partir das %', to_char(public.reserva_abertura(t.id, _data), 'HH24:MI');
  END IF;
  IF fora_do_horario AND _tipo <> 'evento' THEN$r$);
    EXECUTE d;
  END IF;

  -- agente_criar_reserva (ferramenta "Criar reserva (sistema)" do WhatsApp)
  SELECT pg_get_functiondef(p.oid) INTO d FROM pg_proc p
   WHERE p.proname = 'agente_criar_reserva' AND p.pronamespace = 'public'::regnamespace;
  IF d IS NOT NULL AND d NOT LIKE '%reserva_abertura%'
     AND position('  IF limite IS NOT NULL AND _horario > limite THEN' IN d) > 0 THEN
    d := replace(d, '  IF limite IS NOT NULL AND _horario > limite THEN',
$r$  IF _horario < public.reserva_abertura(t.id, _data) THEN
    RETURN jsonb_build_object('ok', false, 'erro', 'HORARIO_ANTES_DA_ABERTURA',
      'abertura', public.ia_fmt_hora(public.reserva_abertura(t.id, _data)), 'data', _data::text);
  END IF;
  IF limite IS NOT NULL AND _horario > limite THEN$r$);
    EXECUTE d;
  END IF;

  -- agente_alterar_reserva (só quando a mudança mexe em data ou horário)
  SELECT pg_get_functiondef(p.oid) INTO d FROM pg_proc p
   WHERE p.proname = 'agente_alterar_reserva' AND p.pronamespace = 'public'::regnamespace;
  IF d IS NOT NULL AND d NOT LIKE '%reserva_abertura%'
     AND position('  IF v_data IS NOT NULL AND v_hor IS NOT NULL THEN' IN d) > 0 THEN
    d := replace(d, '  IF v_data IS NOT NULL AND v_hor IS NOT NULL THEN',
$r$  IF (_data IS NOT NULL OR _horario IS NOT NULL) AND v_data IS NOT NULL AND v_hor IS NOT NULL
     AND v_hor < public.reserva_abertura(t.id, v_data) THEN
    RETURN jsonb_build_object('ok', false, 'erro', 'HORARIO_ANTES_DA_ABERTURA',
      'abertura', public.ia_fmt_hora(public.reserva_abertura(t.id, v_data)), 'data', v_data::text);
  END IF;

  IF v_data IS NOT NULL AND v_hor IS NOT NULL THEN$r$);
    EXECUTE d;
  END IF;
END
$mig$;

-- ---------------------------------------------------------------------------
-- 2) Dados ao vivo para os agentes (WhatsApp e Instagram leem a mesma base)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.ia_contexto_ao_vivo(_slug text)
RETURNS text
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE t public.tenants; txt text; fer text; esp text; blq text;
        hoje date := (now() AT TIME ZONE 'America/Sao_Paulo')::date;
BEGIN
  SELECT * INTO t FROM public.tenants WHERE slug = lower(_slug) AND ativo = true;
  IF NOT FOUND THEN RETURN ''; END IF;
  txt := E'\n---\n\n# DADOS AO VIVO DO TEGGLY (cadastro atual da casa no sistema; PREVALECEM sobre qualquer horário ou regra citada em outro trecho desta base)\n'
      || 'HOJE é ' || to_char(hoje, 'DD/MM/YYYY') || ' e AMANHÃ é ' || to_char(hoje + 1, 'DD/MM/YYYY')
      || E' (horário de Brasília). Reserva com data igual a hoje é "hoje", nunca "amanhã".\n'
      || E'JANELA REAL DE RESERVA DE MESA E ANIVERSÁRIO (mesma fonte do site de reservas; qualquer quantidade de pessoas):\n'
      || '- Segunda a sexta: das 11h às ' || COALESCE(public.ia_fmt_hora(t.horario_limite_semana), 'sem limite cadastrado') || E' (último horário aceito)\n'
      || '- Sábado: das 12h às ' || COALESCE(public.ia_fmt_hora(COALESCE(t.horario_limite_sabado, t.horario_limite_fim_semana)), 'sem limite cadastrado') || E' (último horário aceito)\n'
      || '- Domingo e feriados: das 12h às ' || COALESCE(public.ia_fmt_hora(t.horario_limite_fim_semana), 'sem limite cadastrado') || E' (último horário aceito)\n'
      || E'Ao responder sobre horário de reserva, use SOMENTE estes valores. NUNCA informe, sugira, aceite nem tente reservar horário antes da abertura ou depois do último horário aceito, nem em dia de agenda fechada: o sistema recusa. Se a pessoa pedir um horário fora da janela, explique a janela real do dia e ofereça um horário dentro dela. Fora da janela só existe evento fechado com mais de 50 pessoas, tratado pela equipe (Simone).\n';

  SELECT string_agg('- ' || to_char(f.data, 'DD/MM/YYYY') || COALESCE(' (' || f.motivo || ')', ''), E'\n' ORDER BY f.data)
    INTO fer FROM public.feriados_do_tenant(t.slug) f WHERE f.data BETWEEN hoje AND hoje + 60;
  IF fer IS NOT NULL THEN
    txt := txt || E'Feriados cadastrados nos próximos 60 dias (usam a janela e o limite de domingo):\n' || fer || E'\n';
  END IF;

  SELECT string_agg('- ' || to_char(h.data, 'DD/MM/YYYY') || ': horário-limite ' || public.ia_fmt_hora(h.horario_limite) || COALESCE(' (' || h.motivo || ')', ''), E'\n' ORDER BY h.data)
    INTO esp FROM public.horarios_especiais h WHERE h.tenant_id = t.id AND h.data BETWEEN hoje AND hoje + 60;
  IF esp IS NOT NULL THEN
    txt := txt || E'Horários especiais cadastrados (substituem o limite normal nessas datas):\n' || esp || E'\n';
  END IF;

  SELECT string_agg('- ' || to_char(b.data, 'DD/MM/YYYY')
           || CASE WHEN b.hora_inicio IS NULL AND b.hora_fim IS NULL THEN ' (dia inteiro)'
                   ELSE ' (' || COALESCE('a partir das ' || public.ia_fmt_hora(b.hora_inicio), '')
                             || CASE WHEN b.hora_inicio IS NOT NULL AND b.hora_fim IS NOT NULL THEN ' ' ELSE '' END
                             || COALESCE('até ' || public.ia_fmt_hora(b.hora_fim), '') || ')' END
           || COALESCE(': ' || b.motivo, ''), E'\n' ORDER BY b.data, b.hora_inicio)
    INTO blq FROM public.agenda_bloqueios b WHERE b.tenant_id = t.id AND b.data BETWEEN hoje AND hoje + 60;
  IF blq IS NOT NULL THEN
    txt := txt || E'Datas e faixas SEM reserva na agenda do sistema (próximos 60 dias; nessas datas não ofereça nem tente reservar; bloqueio de agenda não significa necessariamente casa fechada, para o motivo use a seção 23 da base):\n' || blq || E'\n';
  END IF;
  RETURN txt;
END $function$;
REVOKE ALL ON FUNCTION public.ia_contexto_ao_vivo(text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.ia_contexto_ao_vivo(text) TO service_role;

-- ---------------------------------------------------------------------------
-- 3) Regra exata da Simone na base de conhecimento (só evento com MAIS de 50 pessoas)
-- ---------------------------------------------------------------------------
UPDATE public.ia_base_conhecimento
SET conteudo = replace(replace(
  regexp_replace(regexp_replace(regexp_replace(conteudo,
    'Grandes eventos \(evento grande, fechamento da casa[^\n]*',
    $t$Grandes eventos ACIMA de 50 pessoas (mais de 50: evento grande, fechamento da casa, confraternização de empresa, casamento, festa, evento personalizado): contato Simone +55 31 98801-0243. REGRA EXATA DA SIMONE: só passe o contato da Simone quando o evento tiver MAIS de 50 pessoas (ou for casamento). Reserva de até 50 pessoas (por exemplo 20, 30 ou 50) você conduz normalmente, sem passar o contato da Simone. Se a pessoa quiser fechar a casa para um grupo menor (por exemplo 20 pessoas) pagando o valor equivalente a 50 pessoas, também NÃO passe o contato da Simone: conduza você mesma (pacotes e valor do mínimo de 50 pessoas, 50% na reserva e 50% no dia), colete data e pacote e chame Avisar equipe uma vez para a equipe combinar o pagamento por aqui. Não enviar esse contato para uma reserva comum.$t$),
    'Nunca diga que um evento particular é possível com menos de 50 pessoas:[^\n]*',
    $t$Evento particular (contrato de evento) tem mínimo de 50 pessoas, fixo e não negociável pela IA: nunca ofereça desconto nem reduza o mínimo. Se a pessoa tiver menos de 50 e quiser fechar a casa, só é possível pagando o valor equivalente a 50 pessoas (sem desconto) e você conduz isso sem passar o contato da Simone. Se não quiser fechar a casa, é reserva comum com comanda individual (seção 7).$t$),
    'ROTEIRO DE EVENTO NO WHATSAPP:[^\n]*',
    $t$ROTEIRO DE EVENTO NO WHATSAPP: quando a pessoa falar de evento, festa, fechar a casa ou confraternização grande, pergunte quantas pessoas. (a) ATÉ 50 pessoas (50 inclusive): NÃO passe o contato da Simone. Se quiser apenas reservar mesa, é reserva normal no funcionamento normal da casa (comanda individual a partir de 15 pessoas): faça a reserva pelo sistema, dentro do horário. Se quiser FECHAR A CASA só para o grupo, é possível pagando o valor equivalente a 50 pessoas: conduza você mesma (pacotes R$ 110, R$ 160, R$ 180 e R$ 200 por pessoa, calculados sobre 50 pessoas, 5 horas, couvert de banda R$ 10/pessoa quando aplicável, 50% na reserva e 50% no dia), colete data e pacote e chame Avisar equipe uma vez. (b) MAIS de 50 pessoas: pergunte se a pessoa quer FECHAR A CASA só para o grupo (evento: casa exclusiva, paga, fechada com a Simone) ou apenas reservar mesa no horário normal (reserva comum, feita por você no sistema, sem fechar a casa e sem acionar a equipe). Se quiser fechar a casa, envie os pacotes e passe o contato da Simone, +55 31 98801-0243, para fechar. Nunca crie reserva de evento pelo WhatsApp e nunca diga que o evento está confirmado: valores, data e horário são negociados e confirmados pela equipe.$t$),
  'e já ofereça enviar o link de reserva ou o contato da Simone',
  'e já ofereça enviar o link de reserva (o contato da Simone só para evento com mais de 50 pessoas)'),
  E'Grandes eventos: Simone — +55 31 98801-0243',
  E'Grandes eventos (mais de 50 pessoas): Simone — +55 31 98801-0243')
WHERE tenant_slug = 'iracema'
  AND conteudo NOT LIKE '%REGRA EXATA DA SIMONE%';

-- ---------------------------------------------------------------------------
-- 4) Pausa do agente do Instagram (geral e por conversa)
-- ---------------------------------------------------------------------------
ALTER TABLE public.ia_agente_config ADD COLUMN IF NOT EXISTS instagram_ativo boolean NOT NULL DEFAULT true;

CREATE TABLE IF NOT EXISTS public.ia_instagram_conversa (
  tenant_slug text NOT NULL,
  igsid text NOT NULL,
  ultimo_texto text,
  ultima_mid text,
  ultima_msg_em timestamptz NOT NULL DEFAULT now(),
  pausada boolean NOT NULL DEFAULT false,
  pausado_ate timestamptz, -- NULL com pausada = até alguém religar
  pausada_por uuid,
  PRIMARY KEY (tenant_slug, igsid)
);
CREATE INDEX IF NOT EXISTS ia_instagram_conversa_recentes
  ON public.ia_instagram_conversa (tenant_slug, ultima_msg_em DESC);

ALTER TABLE public.ia_instagram_conversa ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.ia_instagram_conversa FROM PUBLIC, anon, authenticated;
GRANT ALL ON public.ia_instagram_conversa TO service_role;
-- Sem policies: o painel só acessa pelas funções abaixo.

-- n8n: registra a mensagem e diz se o agente pode responder. Também descarta webhook repetido
-- (mesma mid). Chamada ANTES de acionar o agente.
CREATE OR REPLACE FUNCTION public.ia_instagram_gate(_slug text, _igsid text, _texto text, _mid text DEFAULT NULL)
RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $$
DECLARE slug text := lower(_slug); ativo boolean; c public.ia_instagram_conversa;
BEGIN
  IF COALESCE(length(trim(_igsid)), 0) = 0 THEN
    RETURN jsonb_build_object('responder', false, 'motivo', 'sem_id');
  END IF;
  PERFORM pg_advisory_xact_lock(hashtext('ig:' || slug || ':' || _igsid));

  DELETE FROM public.ia_instagram_conversa
   WHERE tenant_slug = slug AND NOT pausada AND ultima_msg_em < now() - interval '60 days';

  SELECT * INTO c FROM public.ia_instagram_conversa WHERE tenant_slug = slug AND igsid = _igsid;
  IF FOUND AND NULLIF(_mid, '') IS NOT NULL AND c.ultima_mid = _mid THEN
    RETURN jsonb_build_object('responder', false, 'motivo', 'duplicada');
  END IF;

  INSERT INTO public.ia_instagram_conversa (tenant_slug, igsid, ultimo_texto, ultima_mid, ultima_msg_em)
  VALUES (slug, _igsid, left(COALESCE(_texto, ''), 160), NULLIF(_mid, ''), now())
  ON CONFLICT (tenant_slug, igsid) DO UPDATE
    SET ultimo_texto = EXCLUDED.ultimo_texto, ultima_mid = EXCLUDED.ultima_mid, ultima_msg_em = now()
  RETURNING * INTO c;

  ativo := COALESCE((SELECT g.instagram_ativo FROM public.ia_agente_config g WHERE g.tenant_slug = slug), true);
  IF NOT ativo THEN
    RETURN jsonb_build_object('responder', false, 'motivo', 'ia_desligada');
  END IF;
  IF c.pausada AND (c.pausado_ate IS NULL OR c.pausado_ate > now()) THEN
    RETURN jsonb_build_object('responder', false, 'motivo', 'conversa_pausada');
  END IF;
  RETURN jsonb_build_object('responder', true, 'motivo', 'ok');
END $$;
REVOKE ALL ON FUNCTION public.ia_instagram_gate(text, text, text, text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.ia_instagram_gate(text, text, text, text) TO service_role;

-- Painel: estado do agente do Instagram.
CREATE OR REPLACE FUNCTION public.ia_instagram_estado(_slug text)
RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $$
DECLARE t public.tenants;
BEGIN
  SELECT * INTO t FROM public.tenants WHERE slug = lower(_slug);
  IF NOT FOUND OR NOT COALESCE(public.has_role(auth.uid(), 'super_admin'::app_role) OR public.has_tenant_role(auth.uid(), t.id), false) THEN
    RAISE EXCEPTION 'Sem permissao';
  END IF;
  RETURN jsonb_build_object(
    'ativo', COALESCE((SELECT c.instagram_ativo FROM public.ia_agente_config c WHERE c.tenant_slug = t.slug), true),
    'conversas', COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
               'igsid', x.igsid, 'ultimo_texto', x.ultimo_texto, 'ultima_msg_em', x.ultima_msg_em,
               'pausada', (x.pausada AND (x.pausado_ate IS NULL OR x.pausado_ate > now())),
               'pausado_ate', x.pausado_ate)
             ORDER BY x.pausada DESC, x.ultima_msg_em DESC)
        FROM (SELECT * FROM public.ia_instagram_conversa i
               WHERE i.tenant_slug = t.slug
                 AND (i.pausada OR i.ultima_msg_em > now() - interval '14 days')
               ORDER BY i.pausada DESC, i.ultima_msg_em DESC LIMIT 30) x
    ), '[]'::jsonb)
  );
END $$;

-- Painel: liga/desliga o agente no Instagram inteiro.
CREATE OR REPLACE FUNCTION public.ia_instagram_definir_global(_slug text, _ativo boolean)
RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $$
DECLARE t public.tenants;
BEGIN
  SELECT * INTO t FROM public.tenants WHERE slug = lower(_slug);
  IF NOT FOUND OR NOT COALESCE(public.has_role(auth.uid(), 'super_admin'::app_role) OR public.has_tenant_role(auth.uid(), t.id), false) THEN
    RAISE EXCEPTION 'Sem permissao';
  END IF;
  INSERT INTO public.ia_agente_config (tenant_slug, instagram_ativo, atualizado_em, atualizado_por)
  VALUES (t.slug, COALESCE(_ativo, true), now(), auth.uid())
  ON CONFLICT (tenant_slug) DO UPDATE
    SET instagram_ativo = EXCLUDED.instagram_ativo, atualizado_em = now(), atualizado_por = auth.uid();
  RETURN public.ia_instagram_estado(t.slug);
END $$;

-- Painel: pausa/retoma o agente numa conversa do Instagram. _horas NULL = até religar.
CREATE OR REPLACE FUNCTION public.ia_instagram_definir_conversa(_slug text, _igsid text, _pausado boolean, _horas integer DEFAULT NULL)
RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $$
DECLARE t public.tenants;
BEGIN
  SELECT * INTO t FROM public.tenants WHERE slug = lower(_slug);
  IF NOT FOUND OR NOT COALESCE(public.has_role(auth.uid(), 'super_admin'::app_role) OR public.has_tenant_role(auth.uid(), t.id), false) THEN
    RAISE EXCEPTION 'Sem permissao';
  END IF;
  IF COALESCE(length(trim(_igsid)), 0) = 0 THEN RAISE EXCEPTION 'Conversa invalida'; END IF;
  INSERT INTO public.ia_instagram_conversa (tenant_slug, igsid, pausada, pausado_ate, pausada_por)
  VALUES (t.slug, _igsid, COALESCE(_pausado, false),
          CASE WHEN COALESCE(_pausado, false) AND _horas IS NOT NULL THEN now() + make_interval(hours => _horas) END,
          auth.uid())
  ON CONFLICT (tenant_slug, igsid) DO UPDATE
    SET pausada = EXCLUDED.pausada, pausado_ate = EXCLUDED.pausado_ate, pausada_por = auth.uid();
  RETURN public.ia_instagram_estado(t.slug);
END $$;

REVOKE ALL ON FUNCTION public.ia_instagram_estado(text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.ia_instagram_definir_global(text, boolean) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.ia_instagram_definir_conversa(text, text, boolean, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.ia_instagram_estado(text) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.ia_instagram_definir_global(text, boolean) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.ia_instagram_definir_conversa(text, text, boolean, integer) TO authenticated, service_role;
