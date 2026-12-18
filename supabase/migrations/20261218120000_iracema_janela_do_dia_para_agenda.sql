-- Ferramenta "Consultar agenda" dos agentes passa a trazer dia da semana, abertura e ultimo horario
-- aceito da data consultada (o modelo errava o dia da semana e a janela ao calcular de cabeca).
-- Aditiva e idempotente.
CREATE OR REPLACE FUNCTION public.reserva_janela_do_dia(_slug text, _data date)
RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $$
DECLARE t public.tenants; esp time; lim time; fds boolean;
        dias text[] := ARRAY['domingo','segunda-feira','terça-feira','quarta-feira','quinta-feira','sexta-feira','sábado'];
BEGIN
  SELECT * INTO t FROM public.tenants WHERE slug = lower(_slug) AND ativo = true;
  IF NOT FOUND OR _data IS NULL THEN RETURN NULL; END IF;
  SELECT h.horario_limite INTO esp FROM public.horarios_especiais h WHERE h.tenant_id = t.id AND h.data = _data;
  IF esp IS NOT NULL THEN
    lim := esp;
  ELSE
    fds := extract(dow FROM _data) IN (0, 6) OR EXISTS (SELECT 1 FROM public.feriados f WHERE f.tenant_id = t.id AND f.data = _data);
    lim := CASE WHEN fds THEN t.horario_limite_fim_semana ELSE t.horario_limite_semana END;
    IF extract(dow FROM _data) = 6 AND t.horario_limite_sabado IS NOT NULL THEN lim := t.horario_limite_sabado; END IF;
  END IF;
  RETURN jsonb_build_object(
    'data', _data::text,
    'dia_da_semana', dias[extract(dow FROM _data)::int + 1],
    'abertura', public.ia_fmt_hora(public.reserva_abertura(t.id, _data)),
    'ultimo_horario_aceito', public.ia_fmt_hora(lim),
    'horario_especial', esp IS NOT NULL);
END $$;
REVOKE ALL ON FUNCTION public.reserva_janela_do_dia(text, date) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.reserva_janela_do_dia(text, date) TO service_role;
