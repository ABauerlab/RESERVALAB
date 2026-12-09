-- Modo catalogo (vitrine com pedido pelo WhatsApp), pensado para quem vende produtos e nao recebe
-- reservas (ex.: confeitaria). Reaproveita o cardapio digital: mesmas categorias e itens.
--  * tenants.modo_catalogo: a pagina publica troca "Reservar mesa" por "Pedir pelo WhatsApp".
--  * tenant_perfil.catalogo_mostrar_precos: a dona escolhe se os precos aparecem para o cliente.
-- Nao afeta as demais empresas (padrao: false e true, respectivamente).

ALTER TABLE public.tenants
  ADD COLUMN IF NOT EXISTS modo_catalogo boolean NOT NULL DEFAULT false;

ALTER TABLE public.tenant_perfil
  ADD COLUMN IF NOT EXISTS catalogo_mostrar_precos boolean NOT NULL DEFAULT true;

CREATE OR REPLACE FUNCTION public.cardapio_do_tenant(_slug text)
RETURNS jsonb
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO 'public'
AS $function$
  SELECT CASE WHEN COALESCE(p.cardapio_publicado, false) THEN
    jsonb_build_object(
      'nome', t.nome,
      'layout', p.cardapio_layout,
      'modo_catalogo', t.modo_catalogo,
      'whatsapp', CASE WHEN t.modo_catalogo THEN t.whatsapp ELSE NULL END,
      'mostrar_precos', COALESCE(p.catalogo_mostrar_precos, true),
      'categorias', COALESCE((
        SELECT jsonb_agg(
          jsonb_build_object(
            'id', c.id, 'nome', c.nome, 'descricao', c.descricao,
            'itens', COALESCE((
              SELECT jsonb_agg(
                jsonb_build_object('id', i.id, 'nome', i.nome, 'descricao', i.descricao,
                                   'preco_centavos',
                                   CASE WHEN COALESCE(p.catalogo_mostrar_precos, true)
                                        THEN i.preco_centavos ELSE NULL END,
                                   'imagem_url', i.imagem_url,
                                   'destaque', i.destaque)
                ORDER BY i.ordem, i.nome)
              FROM public.cardapio_itens i
              WHERE i.categoria_id = c.id AND i.tenant_id = t.id AND i.ativo), '[]'::jsonb))
          ORDER BY c.ordem, c.nome)
        FROM public.cardapio_categorias c
        WHERE c.tenant_id = t.id AND c.ativo), '[]'::jsonb))
    ELSE NULL END
  FROM public.tenants t
  LEFT JOIN public.tenant_perfil p ON p.tenant_id = t.id
  WHERE t.slug = lower(_slug) AND t.ativo = true;
$function$;
