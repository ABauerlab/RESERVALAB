-- Causa de clientes sem resposta no WhatsApp (08/12/2026): a memoria do agente guardava os rastros
-- de ferramenta (mensagem "ai" com tool_calls e mensagem "tool"). A janela de 10 mensagens corta
-- esses pares ao meio e o Gemini responde 400 ("function call turn comes immediately after a user
-- turn or after a function response turn"), entao o agente nao respondia.
-- Passa a guardar so as falas (cliente e Dona Iracema). Rastros de ferramenta nao entram mais e
-- os ja gravados saem. A IA reconsulta a ferramenta quando precisar.

CREATE OR REPLACE FUNCTION public.ia_chat_sem_rastro_de_ferramenta()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
  IF NEW.message ->> 'type' = 'tool'
     OR jsonb_array_length(COALESCE(NEW.message -> 'tool_calls', '[]'::jsonb)) > 0 THEN
    RETURN NULL;
  END IF;
  RETURN NEW;
END
$function$;

DROP TRIGGER IF EXISTS ia_chat_sem_rastro ON public.n8n_chat_histories_iracema;
CREATE TRIGGER ia_chat_sem_rastro BEFORE INSERT ON public.n8n_chat_histories_iracema
  FOR EACH ROW EXECUTE FUNCTION public.ia_chat_sem_rastro_de_ferramenta();

DROP TRIGGER IF EXISTS ia_chat_sem_rastro ON public.n8n_chat_histories_iracema_instagram;
CREATE TRIGGER ia_chat_sem_rastro BEFORE INSERT ON public.n8n_chat_histories_iracema_instagram
  FOR EACH ROW EXECUTE FUNCTION public.ia_chat_sem_rastro_de_ferramenta();

DELETE FROM public.n8n_chat_histories_iracema
 WHERE message ->> 'type' = 'tool'
    OR jsonb_array_length(COALESCE(message -> 'tool_calls', '[]'::jsonb)) > 0;

DELETE FROM public.n8n_chat_histories_iracema_instagram
 WHERE message ->> 'type' = 'tool'
    OR jsonb_array_length(COALESCE(message -> 'tool_calls', '[]'::jsonb)) > 0;
