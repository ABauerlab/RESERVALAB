-- O formulario de reservas do site ignorava public.horarios_especiais e travava 11/12 (sexta com bar
-- a noite) no limite normal de 13h. Expoe os horarios especiais da empresa para o site e fecha o
-- intervalo entre o almoco (ate 15h) e o bar (a partir de 18h) em 11/12/2026.

CREATE OR REPLACE FUNCTION public.horarios_especiais_do_tenant(_slug text)
 RETURNS TABLE(data date, horario_limite time without time zone)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT h.data, h.horario_limite
    FROM public.horarios_especiais h
    JOIN public.tenants t ON t.id = h.tenant_id
   WHERE t.slug = lower(_slug) AND t.ativo = true AND h.data >= current_date
   ORDER BY h.data
$function$;
GRANT EXECUTE ON FUNCTION public.horarios_especiais_do_tenant(text) TO anon, authenticated;

INSERT INTO public.horarios_especiais (tenant_id, data, horario_limite, motivo)
SELECT t.id, date '2026-12-11', time '22:00',
       'Sexta 11/12: almoço até 15h e bar à noite das 18h às 23h (samba do Tininho às 19h30)'
  FROM public.tenants t WHERE t.slug = 'iracema'
   AND NOT EXISTS (SELECT 1 FROM public.horarios_especiais h WHERE h.tenant_id = t.id AND h.data = date '2026-12-11');

INSERT INTO public.agenda_bloqueios (tenant_id, data, hora_inicio, hora_fim, motivo)
SELECT t.id, date '2026-12-11', time '15:30', time '17:59', 'Casa fechada entre o almoço e o bar'
  FROM public.tenants t WHERE t.slug = 'iracema'
   AND NOT EXISTS (SELECT 1 FROM public.agenda_bloqueios b
                    WHERE b.tenant_id = t.id AND b.data = date '2026-12-11' AND b.hora_inicio = time '15:30');
