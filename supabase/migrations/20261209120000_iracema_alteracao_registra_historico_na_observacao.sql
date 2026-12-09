-- Quando a cliente altera a reserva pelo WhatsApp, a observacao antiga (ex.: "mesa lateral")
-- continuava igual e confundia a operacao. Agora, a cada alteracao, a funcao acrescenta uma
-- linha datada com o que mudou (antes -> depois) e avisa que vale o pedido mais recente.
-- Nada do que a cliente escreveu e apagado.

CREATE OR REPLACE FUNCTION public.agente_alterar_reserva(_slug text, _telefone text, _codigo text, _data date DEFAULT NULL::date, _horario time without time zone DEFAULT NULL::time without time zone, _quantidade integer DEFAULT NULL::integer, _area text DEFAULT NULL::text, _observacoes text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  t public.tenants;
  r public.reservas;
  v_data date; v_hor time; v_qtd int; v_area public.reserva_area;
  limite time; especial time; fds boolean; cap jsonb; precisa int; restante int; col text;
  fora_do_horario boolean := false;
  v_mudancas text := '';
  v_nota text;
BEGIN
  SELECT * INTO t FROM public.tenants WHERE slug = lower(_slug) AND ativo = true;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'erro', 'EMPRESA_NAO_ENCONTRADA'); END IF;

  SELECT * INTO r FROM public.reservas WHERE tenant_id = t.id AND codigo_acompanhamento = upper(trim(_codigo));
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'erro', 'RESERVA_NAO_ENCONTRADA'); END IF;
  IF public.ia_tel_chave(r.telefone) <> public.ia_tel_chave(_telefone) THEN
    RETURN jsonb_build_object('ok', false, 'erro', 'RESERVA_DE_OUTRO_TELEFONE');
  END IF;
  IF r.status IN ('cancelada', 'finalizada') THEN
    RETURN jsonb_build_object('ok', false, 'erro', 'RESERVA_NAO_ALTERAVEL', 'status', r.status::text);
  END IF;
  IF _data IS NULL AND _horario IS NULL AND _quantidade IS NULL AND NULLIF(_area, '') IS NULL AND NULLIF(_observacoes, '') IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'erro', 'NADA_PARA_ALTERAR');
  END IF;

  v_data := COALESCE(_data, r.data);
  v_hor := COALESCE(_horario, r.horario);
  v_qtd := COALESCE(_quantidade, r.quantidade);

  IF r.tipo IN ('evento', 'casamento') OR r.confirmacao_manual_necessaria THEN
    RETURN jsonb_build_object('ok', false, 'erro', 'PRECISA_EQUIPE');
  END IF;
  IF v_qtd IS NOT NULL AND v_qtd < 1 THEN
    RETURN jsonb_build_object('ok', false, 'erro', 'QUANTIDADE_INVALIDA');
  END IF;

  IF NULLIF(_area, '') IS NOT NULL THEN
    IF lower(_area) NOT IN ('interna', 'externa', 'sem_preferencia', 'salao', 'fundos', 'corredor', 'varanda') THEN
      RETURN jsonb_build_object('ok', false, 'erro', 'AREA_INVALIDA');
    END IF;
    v_area := lower(_area)::public.reserva_area;
  END IF;

  IF v_data IS NOT NULL AND v_data < (now() AT TIME ZONE 'America/Sao_Paulo')::date THEN
    RETURN jsonb_build_object('ok', false, 'erro', 'DATA_PASSADA');
  END IF;

  IF v_data IS NOT NULL AND v_hor IS NOT NULL THEN
    SELECT h.horario_limite INTO especial FROM public.horarios_especiais h
     WHERE h.tenant_id = t.id AND h.data = v_data;
    IF especial IS NOT NULL THEN
      limite := especial;
    ELSE
      fds := extract(dow FROM v_data) IN (0, 6)
        OR EXISTS (SELECT 1 FROM public.feriados f WHERE f.tenant_id = t.id AND f.data = v_data);
      limite := CASE WHEN fds THEN t.horario_limite_fim_semana ELSE t.horario_limite_semana END;
      IF extract(dow FROM v_data) = 6 AND t.horario_limite_sabado IS NOT NULL THEN limite := t.horario_limite_sabado; END IF;
    END IF;
    IF limite IS NOT NULL AND v_hor > limite THEN
      fora_do_horario := true;
    END IF;
  END IF;

  IF fora_do_horario THEN
    INSERT INTO public.alteracoes_pendentes (tenant_id, reserva_id, data_nova, horario_nova, quantidade_nova, area_nova, observacoes_nova)
    VALUES (t.id, r.id, v_data, v_hor, v_qtd, v_area, NULLIF(_observacoes, ''))
    ON CONFLICT (reserva_id, status)
    DO UPDATE SET data_nova = EXCLUDED.data_nova, horario_nova = EXCLUDED.horario_nova,
                  quantidade_nova = EXCLUDED.quantidade_nova, area_nova = EXCLUDED.area_nova,
                  observacoes_nova = EXCLUDED.observacoes_nova, created_at = now();
    RETURN jsonb_build_object('ok', false, 'erro', 'ALTERACAO_PRECISA_CONFIRMACAO_MANUAL_DA_EQUIPE',
      'limite', public.ia_fmt_hora(limite), 'data', v_data::text, 'horario_pedido', public.ia_fmt_hora(v_hor));
  END IF;

  IF v_data IS NOT NULL AND EXISTS (
    SELECT 1 FROM public.agenda_bloqueios b
     WHERE b.tenant_id = t.id AND b.data = v_data
       AND ((b.hora_inicio IS NULL AND b.hora_fim IS NULL)
            OR (v_hor IS NOT NULL AND v_hor >= COALESCE(b.hora_inicio, time '00:00') AND v_hor <= COALESCE(b.hora_fim, time '23:59')))
  ) THEN
    RETURN jsonb_build_object('ok', false, 'erro', 'DATA_OU_HORARIO_BLOQUEADO', 'data', v_data::text);
  END IF;

  IF v_data IS NOT NULL AND v_qtd IS NOT NULL AND (v_data IS DISTINCT FROM r.data OR v_qtd > COALESCE(r.quantidade, 0)) THEN
    BEGIN
      cap := (public.capacidade_do_dia(t.slug, v_data))::text::jsonb;
      restante := NULLIF(cap ->> 'dia_restante', '')::int;
      precisa := CASE WHEN v_data IS DISTINCT FROM r.data THEN v_qtd ELSE v_qtd - COALESCE(r.quantidade, 0) END;
      IF restante IS NOT NULL AND precisa > restante THEN
        RETURN jsonb_build_object('ok', false, 'erro', 'SEM_VAGAS', 'dia_restante', restante, 'data', v_data::text);
      END IF;
    EXCEPTION WHEN OTHERS THEN
      NULL;
    END;
  END IF;

  v_mudancas := concat_ws(', ',
    CASE WHEN v_data IS DISTINCT FROM r.data THEN 'data ' || to_char(r.data, 'DD/MM') || ' -> ' || to_char(v_data, 'DD/MM') END,
    CASE WHEN v_hor IS DISTINCT FROM r.horario THEN 'horario ' || COALESCE(public.ia_fmt_hora(r.horario), '?') || ' -> ' || COALESCE(public.ia_fmt_hora(v_hor), '?') END,
    CASE WHEN v_qtd IS DISTINCT FROM r.quantidade THEN 'pessoas ' || COALESCE(r.quantidade::text, '?') || ' -> ' || COALESCE(v_qtd::text, '?') END,
    CASE WHEN v_area IS NOT NULL AND v_area IS DISTINCT FROM r.area THEN 'area ' || COALESCE(r.area::text, '-') || ' -> ' || v_area::text END);
  IF v_mudancas <> '' THEN
    v_nota := '[ALTERADO via WhatsApp em ' || to_char(now() AT TIME ZONE 'America/Sao_Paulo', 'DD/MM HH24:MI')
      || ': ' || v_mudancas || '. Vale o pedido mais recente; observacoes acima podem estar desatualizadas.]';
  END IF;

  UPDATE public.reservas
     SET data = v_data,
         horario = v_hor,
         quantidade = v_qtd,
         area = COALESCE(v_area, area),
         observacoes = NULLIF(concat_ws(E'\n', NULLIF(observacoes, ''), v_nota, NULLIF(_observacoes, '')), '')
   WHERE id = r.id
   RETURNING * INTO r;

  IF _data IS NOT NULL THEN
    FOREACH col IN ARRAY ARRAY['lembrete_24h_enviado', 'aviso_confirmacao_7d_enviado', 'aviso_confirmacao_2d_enviado'] LOOP
      BEGIN
        EXECUTE format('UPDATE public.reservas SET %I = false WHERE id = $1', col) USING r.id;
      EXCEPTION WHEN undefined_column THEN NULL;
      END;
    END LOOP;
  END IF;

  RETURN jsonb_build_object('ok', true, 'reserva', jsonb_build_object(
    'codigo', r.codigo_acompanhamento, 'data', r.data::text, 'horario', r.horario::text,
    'quantidade', r.quantidade, 'area', r.area::text, 'status', r.status::text, 'observacoes', r.observacoes));
END $function$;
