-- 06/12/2026: remove a trava de criar_reserva que recusava reserva de mais de 50 pessoas quando ja
-- havia outra no mesmo horario (e qualquer reserva quando ja havia uma de mais de 50). A casa quer
-- aceitar o maximo de reservas dentro do horario. Capacidade por dia/horario, se configurada em
-- tenants, continua valendo pelos outros mecanismos. Aplicado em producao.
DO $$
DECLARE d text; novo text;
BEGIN
  d := pg_get_functiondef('public.criar_reserva(text,reserva_tipo,text,text,integer,date,time without time zone,reserva_area,boolean,boolean,text,text)'::regprocedure);
  novo := replace(d, E'    IF grandes > 0 THEN\n      RAISE EXCEPTION ''Data ou horario indisponivel'';\n    END IF;', '');
  novo := replace(novo, E'    IF COALESCE(_quantidade, 0) > 50 AND ocupadas > 0 THEN\n      RAISE EXCEPTION ''Data ou horario indisponivel'';\n    END IF;', '');
  IF novo = d OR position('grandes > 0' IN novo) > 0 OR position('ocupadas > 0' IN novo) > 0 THEN RAISE EXCEPTION 'trava nao removida'; END IF;
  EXECUTE novo;
END $$;
