-- 06/12/2026: regras de horario, reserva pelo agente, cozinha, 08/12 e alerta de IA desligada.
--
-- 1) criar_reserva: reserva de mesa/aniversario/casamento FORA do horario e REJEITADA (qualquer
--    quantidade). Fora do horario so entra pelo fluxo de evento (tipo 'evento'), que fica como
--    "Evento - A negociar" com confirmacao manual da equipe (nunca confirma sozinha).
-- 2) agente_criar_reserva: a Dona Iracema cria (e confirma) reserva comum a partir da conversa.
-- 3) agente_alterar_reserva: 31+ pessoas nao precisa mais de equipe (so evento/casamento).
-- 4) ia_contexto_ao_vivo: sem a frase "grupos ate 30 pessoas / maiores com a equipe".
-- 5) Reconfirmacao nao dispara para reserva em negociacao manual.
-- 6) Base: cozinha fecha 1h antes, roteiro de evento, regra de horario, bloco de 08/12.
-- 7) horario especial de 08/12/2026 (horario de domingo).
-- 8) Alerta ao dono quando a chave geral da IA esta desligada e chega mensagem.

-- 1) criar_reserva ---------------------------------------------------------------------------
DO $$
DECLARE d text; novo text;
BEGIN
  d := pg_get_functiondef('public.criar_reserva(text,reserva_tipo,text,text,integer,date,time without time zone,reserva_area,boolean,boolean,text,text)'::regprocedure);
  novo := replace(d,
    E'  IF fora_do_horario THEN\n    manual := true;\n  END IF;',
    E'  IF fora_do_horario AND _tipo <> ''evento'' THEN\n'
    || E'    RAISE EXCEPTION ''FORA_DO_HORARIO: reserva so ate as %'', to_char(limite, ''HH24:MI'');\n'
    || E'  END IF;\n'
    || E'  IF fora_do_horario THEN\n    manual := true;\n  END IF;');
  IF novo = d THEN RAISE EXCEPTION 'criar_reserva: trecho nao encontrado'; END IF;
  EXECUTE novo;
END $$;

-- 3) agente_alterar_reserva ------------------------------------------------------------------
DO $$
DECLARE d text; novo text;
BEGIN
  d := pg_get_functiondef('public.agente_alterar_reserva(text,text,text,date,time without time zone,integer,text,text)'::regprocedure);
  novo := replace(d,
    'IF r.tipo IN (''evento'', ''casamento'') OR COALESCE(r.quantidade, 0) > 30 OR COALESCE(v_qtd, 0) > 30 THEN',
    'IF r.tipo IN (''evento'', ''casamento'') OR r.confirmacao_manual_necessaria THEN');
  IF novo = d THEN RAISE EXCEPTION 'agente_alterar_reserva: trecho nao encontrado'; END IF;
  EXECUTE novo;
END $$;

-- 4) ia_contexto_ao_vivo ---------------------------------------------------------------------
DO $$
DECLARE d text; novo text;
BEGIN
  d := pg_get_functiondef('public.ia_contexto_ao_vivo(text)'::regprocedure);
  novo := replace(d,
    'Último horário aceito para reservas de mesa e aniversário (grupos até 30 pessoas):',
    'Último horário aceito para reservas de mesa e aniversário (qualquer quantidade de pessoas, dentro do horário):');
  novo := replace(novo,
    'Grupos maiores e eventos são tratados pela equipe.',
    'Depois desse horário o sistema NÃO aceita reserva de mesa, seja qual for o tamanho do grupo; fora do horário só evento, fechado pela equipe (Simone).');
  IF novo = d THEN RAISE EXCEPTION 'ia_contexto_ao_vivo: trecho nao encontrado'; END IF;
  EXECUTE novo;
END $$;

-- 5) reconfirmacao nao dispara para reserva em negociacao manual -----------------------------
DO $$
DECLARE d text; novo text;
BEGIN
  d := pg_get_functiondef('public.reservas_para_reconfirmacao_grande(text,integer,integer)'::regprocedure);
  novo := replace(d,
    'AND r.reconfirmacao_enviada_em IS NULL',
    'AND NOT r.confirmacao_manual_necessaria
     AND r.reconfirmacao_enviada_em IS NULL');
  IF novo = d THEN RAISE EXCEPTION 'reservas_para_reconfirmacao_grande: trecho nao encontrado'; END IF;
  EXECUTE novo;
END $$;

-- 2) agente_criar_reserva --------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.agente_criar_reserva(
  _slug text, _telefone text, _nome text, _quantidade integer, _data date, _horario time without time zone,
  _tipo text DEFAULT 'mesa', _area text DEFAULT NULL, _observacoes text DEFAULT NULL)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE
  t public.tenants;
  v_tipo text := lower(COALESCE(NULLIF(trim(_tipo), ''), 'mesa'));
  limite time; especial time; fds boolean; cap jsonb; restante int;
  v_area public.reserva_area;
  codigo text; ja public.reservas; r public.reservas;
  tel text := regexp_replace(COALESCE(_telefone, ''), '\D', '', 'g');
BEGIN
  SELECT * INTO t FROM public.tenants WHERE slug = lower(_slug) AND ativo = true;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'erro', 'EMPRESA_NAO_ENCONTRADA'); END IF;

  IF v_tipo NOT IN ('mesa', 'aniversario') THEN
    RETURN jsonb_build_object('ok', false, 'erro', 'PRECISA_EQUIPE');
  END IF;
  IF length(tel) < 10 THEN RETURN jsonb_build_object('ok', false, 'erro', 'TELEFONE_INVALIDO'); END IF;
  IF _nome IS NULL OR length(trim(_nome)) < 2 THEN RETURN jsonb_build_object('ok', false, 'erro', 'NOME_INVALIDO'); END IF;
  IF COALESCE(_quantidade, 0) < 1 THEN RETURN jsonb_build_object('ok', false, 'erro', 'QUANTIDADE_INVALIDA'); END IF;
  IF _data IS NULL OR _data < (now() AT TIME ZONE 'America/Sao_Paulo')::date THEN
    RETURN jsonb_build_object('ok', false, 'erro', 'DATA_PASSADA_OU_VAZIA');
  END IF;
  IF _horario IS NULL THEN RETURN jsonb_build_object('ok', false, 'erro', 'HORARIO_OBRIGATORIO'); END IF;

  IF NULLIF(_area, '') IS NOT NULL THEN
    IF lower(_area) NOT IN ('interna', 'externa', 'sem_preferencia', 'salao', 'fundos', 'corredor', 'varanda') THEN
      RETURN jsonb_build_object('ok', false, 'erro', 'AREA_INVALIDA');
    END IF;
    v_area := lower(_area)::public.reserva_area;
  END IF;

  SELECT h.horario_limite INTO especial FROM public.horarios_especiais h WHERE h.tenant_id = t.id AND h.data = _data;
  IF especial IS NOT NULL THEN
    limite := especial;
  ELSE
    fds := extract(dow FROM _data) IN (0, 6)
      OR EXISTS (SELECT 1 FROM public.feriados f WHERE f.tenant_id = t.id AND f.data = _data);
    limite := CASE WHEN fds THEN t.horario_limite_fim_semana ELSE t.horario_limite_semana END;
    IF extract(dow FROM _data) = 6 AND t.horario_limite_sabado IS NOT NULL THEN limite := t.horario_limite_sabado; END IF;
  END IF;
  IF limite IS NOT NULL AND _horario > limite THEN
    RETURN jsonb_build_object('ok', false, 'erro', 'HORARIO_ACIMA_DO_LIMITE', 'limite', public.ia_fmt_hora(limite), 'data', _data::text);
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.agenda_bloqueios b
     WHERE b.tenant_id = t.id AND b.data = _data
       AND ((b.hora_inicio IS NULL AND b.hora_fim IS NULL)
            OR (_horario >= COALESCE(b.hora_inicio, time '00:00') AND _horario <= COALESCE(b.hora_fim, time '23:59')))
  ) THEN
    RETURN jsonb_build_object('ok', false, 'erro', 'DATA_OU_HORARIO_BLOQUEADO', 'data', _data::text);
  END IF;

  BEGIN
    cap := public.capacidade_do_dia(t.slug, _data);
    restante := NULLIF(cap ->> 'dia_restante', '')::int;
    IF restante IS NOT NULL AND _quantidade > restante THEN
      RETURN jsonb_build_object('ok', false, 'erro', 'SEM_VAGAS', 'dia_restante', restante, 'data', _data::text);
    END IF;
  EXCEPTION WHEN OTHERS THEN NULL;
  END;

  -- Mesma pessoa, mesmo dia: nao duplica; devolve a reserva que ja existe.
  SELECT * INTO ja FROM public.reservas
   WHERE tenant_id = t.id AND data = _data AND status IN ('pendente', 'confirmada')
     AND public.ia_tel_chave(telefone) = public.ia_tel_chave(tel)
   ORDER BY created_at DESC LIMIT 1;
  IF FOUND THEN
    RETURN jsonb_build_object('ok', false, 'erro', 'JA_EXISTE_RESERVA_NESTA_DATA',
      'reserva', jsonb_build_object('codigo', ja.codigo_acompanhamento, 'data', ja.data::text, 'horario', ja.horario::text,
                                    'quantidade', ja.quantidade, 'status', ja.status::text));
  END IF;

  BEGIN
    codigo := public.criar_reserva(t.slug, v_tipo::public.reserva_tipo, trim(_nome), tel, _quantidade, _data, _horario,
                                   v_area, NULL, NULL, NULL, NULLIF(trim(COALESCE(_observacoes, '')), ''));
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM ILIKE '%indisponivel%' THEN
      RETURN jsonb_build_object('ok', false, 'erro', 'DATA_OU_HORARIO_INDISPONIVEL');
    ELSIF SQLERRM LIKE 'FORA_DO_HORARIO%' THEN
      RETURN jsonb_build_object('ok', false, 'erro', 'HORARIO_ACIMA_DO_LIMITE', 'limite', public.ia_fmt_hora(limite));
    END IF;
    RETURN jsonb_build_object('ok', false, 'erro', 'ERRO_AO_CRIAR', 'detalhe', SQLERRM);
  END;

  -- A pessoa pediu a reserva na conversa: confirma na hora (mesma funcao do "SIM").
  BEGIN
    PERFORM public.confirmar_reserva_por_codigo(codigo);
  EXCEPTION WHEN OTHERS THEN NULL;
  END;

  SELECT * INTO r FROM public.reservas WHERE tenant_id = t.id AND codigo_acompanhamento = codigo;
  RETURN jsonb_build_object('ok', true, 'reserva', jsonb_build_object(
    'codigo', r.codigo_acompanhamento, 'data', r.data::text, 'horario', r.horario::text,
    'quantidade', r.quantidade, 'area', r.area::text, 'status', r.status::text,
    'link_acompanhamento', public.ia_dominio_publico(t.slug) || '/' || t.slug || '/acompanhar/' || r.codigo_acompanhamento));
END $function$;

REVOKE ALL ON FUNCTION public.agente_criar_reserva(text, text, text, integer, date, time, text, text, text) FROM PUBLIC, anon, authenticated;

-- 7) 08/12/2026 funciona com horario de domingo -----------------------------------------------
INSERT INTO public.horarios_especiais (tenant_id, data, horario_limite, motivo)
SELECT t.id, DATE '2026-12-08', TIME '14:00', 'Terça 08/12 funciona com horário de domingo (12h às 17h)'
  FROM public.tenants t
 WHERE t.slug = 'iracema'
   AND NOT EXISTS (SELECT 1 FROM public.horarios_especiais h WHERE h.tenant_id = t.id AND h.data = DATE '2026-12-08');

-- 6) Base de conhecimento --------------------------------------------------------------------
DO $$
DECLARE b text; novo text;
BEGIN
  SELECT conteudo INTO b FROM public.ia_base_conhecimento WHERE tenant_slug = 'iracema';
  novo := b;

  novo := replace(novo,
    'Almoço de sábado e domingo: 12h às 15h (depois disso segue o funcionamento normal da casa até o fechamento), exceto em dias de evento ou com a casa fechada (veja a seção 23 e a ferramenta Consultar eventos em destaque).',
    E'COZINHA: fecha sempre 1 hora antes do fim do funcionamento. Segunda a sexta a cozinha serve até as 14h; sábado até as 18h; domingo até as 16h. Depois desse horário a cozinha não serve mais pratos, mas a casa segue aberta até o fechamento. Em dia de evento ou com a casa fechada, veja a seção 23 e a ferramenta Consultar eventos em destaque.');

  novo := replace(novo,
    E'Reserva de mesa/aniversário (não evento fechado) com mais de 30 pessoas fora do horário normal de funcionamento do dia: o sistema aceita o pedido, mas a reserva fica como "Evento - A negociar" e PRECISA de confirmação manual da equipe - nunca confirme essa reserva pelo WhatsApp, nem diga que já está confirmada. Explique à pessoa que, por ser um grupo grande fora do horário normal, a equipe vai entrar em contato para fechar os detalhes e confirmar, e já aproveite para entender o que ela precisa (pode ser melhor um evento particular, seção 9).',
    E'DENTRO do horário de funcionamento (até o último horário do bloco DADOS AO VIVO) a pessoa pode reservar mesa para QUANTAS PESSOAS quiser: a Dona Iracema faz a reserva direto no sistema com a ferramenta Criar reserva (sistema), sem mandar a pessoa para o link e sem acionar a equipe. FORA do horário o sistema NÃO aceita reserva de mesa, de nenhum tamanho. Fora do horário só existe evento, pelo fluxo de evento (seção 9): fica como "Evento - A negociar", é negociado e confirmado pela equipe/Simone, e NUNCA se manda mensagem de confirmação nem se diz que está confirmado.');

  novo := replace(novo,
    E'\n\n---\n\n# 10. PETS',
    E'\nROTEIRO DE EVENTO NO WHATSAPP: quando a pessoa falar de evento, festa, fechar a casa ou confraternização grande, pergunte quantas pessoas. (a) MENOS de 50 pessoas: NÃO é evento particular. É reserva normal no funcionamento normal da casa (comanda individual a partir de 15 pessoas): faça a reserva pelo sistema, se estiver dentro do horário. (b) 50 pessoas ou mais querendo fechar a casa: é evento. Envie os pacotes (R$ 110, R$ 160, R$ 180 e R$ 200 por pessoa, conforme descrito acima, 5 horas, couvert de banda R$ 10/pessoa quando aplicável, 50% na reserva e 50% no dia) e passe o contato da Simone, +55 31 98801-0243, para fechar. Nunca crie reserva de evento pelo WhatsApp e nunca diga que o evento está confirmado: valores, data e horário são negociados e confirmados pela equipe.\n\n---\n\n# 10. PETS');

  novo := replace(novo,
    E'\n\n## Quarta-feira 23/12/2026',
    E'\n\n## Terça-feira 08/12/2026 - horário de domingo (atualizado em 06/12/2026)\nNesse dia o Iracema funciona com horário de DOMINGO: 12h às 17h (não é o horário normal de terça). A cozinha serve até as 16h. Prato do dia: o da TERÇA-FEIRA (costelinha ao molho barbecue, batatas rústicas e arroz branco), e não a rabada de domingo. Último horário de reserva: 14h. Atração musical só se vier da ferramenta Consultar eventos em destaque. Depois de 08/12/2026 esse bloco sai da base.\n\n## Quarta-feira 23/12/2026');

  IF novo = b THEN RAISE EXCEPTION 'base: nenhum trecho encontrado'; END IF;
  IF position('COZINHA: fecha sempre' IN novo) = 0 OR position('ROTEIRO DE EVENTO' IN novo) = 0
     OR position('Terça-feira 08/12/2026' IN novo) = 0 OR position('DENTRO do horário de funcionamento' IN novo) = 0 THEN
    RAISE EXCEPTION 'base: uma das 4 substituicoes nao aplicou';
  END IF;
  UPDATE public.ia_base_conhecimento SET conteudo = novo WHERE tenant_slug = 'iracema';
END $$;

-- 8) Alerta de IA desligada --------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.ia_alerta_desligada (
  tenant_slug text PRIMARY KEY,
  ultimo_alerta timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.ia_alerta_desligada ENABLE ROW LEVEL SECURITY;

-- Devolve true no maximo 1 vez por hora, so quando a chave GERAL esta desligada.
CREATE OR REPLACE FUNCTION public.ia_alerta_ia_desligada(_slug text)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE ativo boolean;
BEGIN
  SELECT c.whatsapp_ativo INTO ativo FROM public.ia_agente_config c WHERE c.tenant_slug = lower(_slug);
  IF COALESCE(ativo, true) THEN RETURN false; END IF;
  INSERT INTO public.ia_alerta_desligada (tenant_slug, ultimo_alerta) VALUES (lower(_slug), now())
  ON CONFLICT (tenant_slug) DO UPDATE SET ultimo_alerta = now()
   WHERE public.ia_alerta_desligada.ultimo_alerta < now() - interval '1 hour';
  RETURN FOUND;
END $function$;

REVOKE ALL ON FUNCTION public.ia_alerta_ia_desligada(text) FROM PUBLIC, anon, authenticated;
