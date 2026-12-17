-- Agentes (WhatsApp e Instagram) não devem sugerir evento particular / fechar a casa para grupo
-- com menos de 50 pessoas (ex.: 40). Só tratam disso se a pessoa pedir. Idempotente.
UPDATE public.ia_base_conhecimento
SET conteudo = replace(conteudo, 'Evento particular (contrato de evento) tem mínimo de 50 pessoas, fixo e não negociável pela IA:', 'REGRA DE OFERTA: nunca sugira nem ofereça evento particular ou fechar a casa para grupo com menos de 50 pessoas; para 40 pessoas, por exemplo, ofereça reserva comum de mesa (comanda individual a partir de 15 pessoas). Só trate de fechar a casa abaixo de 50 se a PESSOA pedir isso. Evento particular (contrato de evento) tem mínimo de 50 pessoas, fixo e não negociável pela IA:')
WHERE tenant_slug = 'iracema'
  AND conteudo LIKE '%Evento particular (contrato de evento) tem mínimo de 50%'
  AND conteudo NOT LIKE '%REGRA DE OFERTA: nunca sugira%';
