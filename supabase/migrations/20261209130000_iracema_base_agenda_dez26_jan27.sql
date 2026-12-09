-- Agenda de 09/12/2026 a 05/01/2027 + regras de resposta (WhatsApp e Instagram leem a mesma base).
-- Remove o bloco de 08/12 (passou) e substitui o de 23/12.

DO $mig$
DECLARE
  b text;
  pos int;
  cauda text;
BEGIN
  SELECT conteudo INTO b FROM public.ia_base_conhecimento WHERE tenant_slug = 'iracema';
  IF b IS NULL THEN RAISE EXCEPTION 'base do iracema nao encontrada'; END IF;

  -- Seção 20: samba fixo em 2027 e artistas das datas informadas.
  b := replace(b,
    'Samba é um dos gêneros que mais toca na casa. A programação muda semanalmente.',
    'Samba é um dos gêneros que mais toca na casa. A programação muda semanalmente. Em 2027, o samba é fixo todo sábado, a partir de 09/01/2027, às 13h30, com a casa abrindo às 12h; ainda sem artistas confirmados, então responda apenas "samba", sem citar nome. Os artistas só podem ser citados nas datas informadas na seção 23 (12/12/2026 e 19/12/2026: Sergim Santhiago; sexta 11/12/2026: Samba do Tininho).');

  -- Seção 22: contato para eventos e grupos.
  b := replace(b,
    'Grandes eventos: Simone — +55 31 98801-0243',
    E'Eventos e grupos: WhatsApp (31) 98270-7732\nGrandes eventos: Simone — +55 31 98801-0243');

  -- Seção 23: troca os blocos datados por esta agenda.
  pos := position('## Terça-feira 08/12/2026' in b);
  IF pos = 0 THEN RAISE EXCEPTION 'bloco de 08/12 nao encontrado'; END IF;
  b := substring(b FROM 1 FOR pos - 1);

  cauda := $c$## AGENDA 09/12/2026 a 05/01/2027 (atualizada em 09/12/2026)

Sexta 11/12/2026: almoço normal (feijoada), das 11h às 15h. À noite o bar abre das 18h às 23h, com o cardápio normal. Samba do Tininho a partir das 19h30. Ainda aceitamos reservas. Depois de 11/12/2026, remova este item.

Sábados 12/12/2026 e 19/12/2026: a casa abre às 12h, samba com Sergim Santhiago a partir das 13h30, cozinha até as 18h, casa até as 19h. Prato do dia: filé de tilápia, arroz branco, brócolis na manteiga e purê de batatas.

Quarta 23/12/2026: a casa funciona até as 19h, com cozinha até as 18h (igual ao sábado). Em vez de samba, tem chorinho e violão com repertório de pop rock, com Sergim também. NÃO informe o horário da música. Prato do dia: o da quarta (filé de tilápia, arroz branco, brócolis na manteiga e purê de batatas). Depois de 23/12/2026, remova este item.

FECHADOS de 24/12/2026 a 03/01/2027. A casa volta na segunda 04/01/2027, com almoço das 11h às 15h (prato do dia: parmegiana de frango, arroz branco e batata chips). Não há atendimento, almoço nem reserva nos dias fechados.

2027: samba fixo todo sábado, começando em 09/01/2027, a partir das 13h30, com a casa abrindo às 12h. Ainda sem artistas confirmados: responda só "samba".

Pratos do dia seguem iguais, inclusive aos sábados (tilápia) e aos domingos (rabada).

# 24. REGRAS DE RESPOSTA (valem sempre, WhatsApp e Instagram)
- Nunca informe quantas pessoas já estão reservadas (nem total do dia, nem vagas ocupadas). Se perguntarem, diga que a reserva é confirmada pelo sistema no link.
- Sempre diga "no Santa Tereza", nunca "em Santa Tereza".
- Reservas: https://teggly.com.br/iracema
- Eventos e grupos: WhatsApp (31) 98270-7732
$c$;

  b := rtrim(b) || E'\n\n' || cauda;

  UPDATE public.ia_base_conhecimento SET conteudo = b WHERE tenant_slug = 'iracema';
END
$mig$;
