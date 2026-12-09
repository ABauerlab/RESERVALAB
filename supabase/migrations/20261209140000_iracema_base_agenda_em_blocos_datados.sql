-- O job ia_base_limpar_blocos_vencidos apaga toda secao "## ..." cuja primeira data dd/mm/aaaa
-- do titulo ja passou. A agenda de dez/26 a jan/27 estava em um unico bloco (primeira data 09/12)
-- e seria apagada inteira. Aqui ela vira uma secao por item, cada uma com a data de vencimento
-- no titulo, para a limpeza automatica remover cada item depois da data. As regras fixas ficam em
-- secoes sem data (nunca vencem).

DO $mig$
DECLARE
  b text;
  pos int;
BEGIN
  SELECT conteudo INTO b FROM public.ia_base_conhecimento WHERE tenant_slug = 'iracema';
  pos := position('## AGENDA 09/12/2026' in b);
  IF pos = 0 THEN RAISE EXCEPTION 'bloco de agenda nao encontrado'; END IF;
  b := rtrim(substring(b FROM 1 FOR pos - 1));

  b := b || $c$

## Sexta 11/12/2026 - almoço e bar à noite
Almoço normal (feijoada), das 11h às 15h. À noite o bar abre das 18h às 23h, com o cardápio normal. Samba do Tininho a partir das 19h30. Ainda aceitamos reservas.

## Sábado 12/12/2026 - samba com Sergim Santhiago
A casa abre às 12h, samba com Sergim Santhiago a partir das 13h30, cozinha até as 18h, casa até as 19h. Prato do dia: filé de tilápia, arroz branco, brócolis na manteiga e purê de batatas.

## Sábado 19/12/2026 - samba com Sergim Santhiago
A casa abre às 12h, samba com Sergim Santhiago a partir das 13h30, cozinha até as 18h, casa até as 19h. Prato do dia: filé de tilápia, arroz branco, brócolis na manteiga e purê de batatas.

## Quarta 23/12/2026 - chorinho e violão, casa até as 19h
A casa funciona até as 19h, com cozinha até as 18h (igual ao sábado). Em vez de samba, tem chorinho e violão com repertório de pop rock, com Sergim também. NÃO informe o horário da música. Prato do dia: o da quarta (filé de tilápia, arroz branco, brócolis na manteiga e purê de batatas).

## Casa fechada até 03/01/2027 (pausa de fim de ano)
FECHADOS de 24/12/2026 a 03/01/2027: sem atendimento, almoço nem reserva nesses dias. A casa volta na segunda 04/01/2027, com almoço das 11h às 15h (prato do dia: parmegiana de frango, arroz branco e batata chips).

## Samba fixo aos sábados em 2027
Todo sábado, começando em 09/01/2027, a partir das 13h30, com a casa abrindo às 12h. Ainda sem artistas confirmados: responda só "samba". Pratos do dia seguem iguais, inclusive aos sábados (tilápia) e aos domingos (rabada).

## REGRAS DE RESPOSTA (valem sempre, WhatsApp e Instagram)
- Nunca informe quantas pessoas já estão reservadas (nem total do dia, nem vagas ocupadas). Se perguntarem, diga que a reserva é confirmada pelo sistema no link.
- Sempre diga "no Santa Tereza", nunca "em Santa Tereza".
- Reservas: https://teggly.com.br/iracema
- Eventos e grupos: WhatsApp (31) 98270-7732 (número do Iracema)
$c$;

  UPDATE public.ia_base_conhecimento SET conteudo = b WHERE tenant_slug = 'iracema';
END
$mig$;
