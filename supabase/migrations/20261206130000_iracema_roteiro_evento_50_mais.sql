-- 06/12/2026: com 50 pessoas ou mais a Dona Iracema pergunta se e casa fechada (evento, Simone)
-- ou so mesa no horario normal (reserva comum feita por ela). Aplicado em producao.
DO $$
DECLARE b text; novo text;
BEGIN
  SELECT conteudo INTO b FROM public.ia_base_conhecimento WHERE tenant_slug = 'iracema';
  novo := replace(b,
    '(b) 50 pessoas ou mais querendo fechar a casa: é evento. Envie os pacotes',
    '(b) 50 pessoas ou mais: pergunte se a pessoa quer FECHAR A CASA só para o grupo (evento: casa exclusiva, paga, sempre fechada com a Simone) ou apenas reservar mesa no horário normal de funcionamento (reserva comum, de qualquer quantidade, feita por você no sistema, sem fechar a casa e sem acionar a equipe). Se quiser fechar a casa, é evento: envie os pacotes');
  IF novo = b THEN RAISE EXCEPTION 'trecho nao encontrado'; END IF;
  UPDATE public.ia_base_conhecimento SET conteudo = novo WHERE tenant_slug = 'iracema';
END $$;
