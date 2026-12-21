# Iracema: migração das imagens do Goomer para o storage da Teggly

Data: 2026-10-08. Estado do cardápio: **NÃO PUBLICADO** (`tenant_perfil.cardapio_publicado = false`). 63 produtos, 12 categorias.

## Resultado

| Item                                       | Valor                                                                                     |
| ------------------------------------------ | ----------------------------------------------------------------------------------------- |
| Imagens externas identificadas             | 25 (todas em `www.goomer.app/webmenu/iracema/product/.../picture/medium/...`)             |
| Baixadas e gravadas na Teggly              | 25 de 25                                                                                  |
| `imagem_url` ainda apontando para o Goomer | 0                                                                                         |
| Produtos sem foto (nunca tiveram)          | 38                                                                                        |
| Bucket                                     | `tenant-assets` (público para leitura, limite 2 MB, png/jpeg/webp)                        |
| Caminho                                    | `13bb5e82-5d83-4db6-9fdc-aa0653bc83cc/produto-<id do item>.jpg` (pasta do tenant Iracema) |

## Como foi feito

1. As URLs eram públicas: `GET` simples respondeu 200 com `image/jpeg` para as 25, sem login, captcha, cookie ou cabeçalho especial. Nada de proteção foi contornado.
2. Uma função temporária de uso único (`tmp-migrar-imagens-iracema`) baixou cada arquivo, checou assinatura JPEG e tamanho (máx. 2 MB), gravou no bucket e só então atualizou `cardapio_itens.imagem_url`, filtrando por `id` do item **e** `tenant_id` do Iracema e apenas quando a URL antiga ainda era do Goomer (idempotente).
3. A função foi substituída por um stub que responde 410. Pode ser apagada no painel do Supabase (a ferramenta usada não remove funções).
4. Os arquivos foram gravados como vieram (JPEG "medium", 4 a 26 KB). Não houve reprocessamento.

## Validações

- Contagem no banco: 25 itens com URL própria, 0 com Goomer, 38 sem foto.
- 25 objetos em `storage.objects` sob a pasta do tenant.
- Leitura pública de uma imagem: HTTP 200 `image/jpeg`.
- Isolamento: caminho sempre `<tenant_id>/...`; a escrita pelo painel continua protegida pela RLS de storage já existente (pasta do próprio tenant).

## Pendências reais

- As imagens "medium" são pequenas (poucas dezenas de KB). Se o dono quiser fotos maiores, precisa enviar os originais pelo painel (Cardápio, ícone de foto).
- Direitos de uso: as fotos são do restaurante, mas o dono deve confirmar antes de publicar.
- `docs/cardapio/iracema-seed.json` e `docs/database/applied/f12_*.sql` ainda citam as URLs do Goomer como registro histórico da importação. Não fazem parte do app (`src`, `public`, `e2e`, `supabase` estão sem referência ao Goomer).

## Atualização: fotos em melhor qualidade enviadas pelo dono

O dono enviou um pacote com 19 fotos (cerca de 700 px de altura, 53 a 255 KB, JPEG). Elas substituíram as versões pequenas dos mesmos 19 itens (caminho `<tenant>/produto-<id>-hd.jpg`; o arquivo pequeno correspondente foi removido). Sobraram 6 itens com a versão pequena (Amstel 600 ml, Eisenbahn, Heineken, Amstel Lager, Geraldim, Quintal da Jabu). Resultado no banco: 19 em alta, 6 pequenas, 38 sem foto, 0 apontando para o Goomer. O cardápio segue **não publicado**; use "Pré-visualizar" no painel.

## Atualização 11/11/2026: fotos originais do Goomer

Pedido do dono: usar no cardápio do Teggly as fotos do cardápio do Goomer (`iracema.goomer.app/menu`) e deixar sem foto o que não tem.

- Fonte: API pública do próprio menu (`www.goomer.app/webmenu/iracema/menu/...`), versão `large` (JPEG, 24 a 209 KB).
- 22 itens do Teggly casados por nome com produto do Goomer que tem foto. Arquivos em `tenant-assets/<tenant>/produto-<id>-goomer.jpg`, `imagem_url` com `?v=goomer1`.
- 42 itens ficaram **sem foto** (`imagem_url = null`): os que o Goomer não tem foto, os que só existiam como imagem "ensaio" e o Harumaki.
- O Bolinho de Linguiça tem foto no Goomer mas não existe no cardápio do Teggly (cadastrar o item se quiser usar a foto).
- Função temporária `tmp-fotos-goomer-iracema` substituída por stub 410 (pode ser apagada no painel).
- Arquivos antigos (`-ensaio.webp`, `-hd.jpg`) continuam no bucket, sem referência. Limpeza opcional.

Pendente: 90 arquivos `produto-*` (`-ensaio.webp`, `-hd.jpg`, versões pequenas) seguem no bucket sem nenhuma referência em `cardapio_itens`. A exclusão em massa via função temporária foi bloqueada nesta sessão; apagar pelo painel do Supabase (Storage, `tenant-assets`, pasta do tenant) ou autorizar a limpeza.

## Atualização 21/12/2026: cardápio igual ao Goomer (textos e fotos)

Pedido do dono (a gerência do espaço reclamou que títulos e descrições divergiam do cardápio antigo): copiar do Goomer (`iracema.goomer.app/menu`) títulos, descrições e fotos **sem reescrever**, corrigindo só ortografia, acentuação, concordância e pontuação.

- Migration `20261221120000_iracema_cardapio_igual_goomer.sql`: 12 categorias renomeadas e reordenadas como no Goomer; 63 itens com nome e descrição do Goomer; 2 itens novos (Chips de jiló e Costelinha Barbecue, ambos ativos); ordem dos itens igual à do Goomer. Preço, ativo e destaque ficaram para a segunda migration (abaixo).
- Descrição vazia no Goomer ficou vazia (Porção Pãozinho, Acréscimo de Molho, Caipivodcas, Dose Jack Daniel's, Dose Licor 43). Antes havia textos escritos pela equipe.
- Fotos: as 27 do Goomer (versão `large`) em `tenant-assets/<tenant>/produto-<id>-goomer2.jpg`, `imagem_url` com `?v=goomer2`. Função temporária `tmp-fotos-goomer-iracema-2` substituída por stub 410 (apagar no painel).
- Correções feitas sobre o texto do Goomer: Agua→Água, Contra Filé→Contrafilé, Empanada→Empanado (filé), servido/acompanhado→servida/acompanhadas onde o sujeito é feminino ou plural, baunilia→baunilha, Melancita→Melancia, Moscou→Moscow, Caipivokda→Caipivodca, 600ml→600 ml, Antártica→Antarctica, "( a base"→"(à base", "extra virgem"→"extravirgem", "Gin"→"gim" e "Vodka"→"vodca" nas descrições, "Whiskey/whisky Jameson"→"uísque Jameson", maiúsculas no meio de frase, espaços duplos e ponto solto no fim de nomes.
- Fora do Goomer e mantidos como estavam (inativos): Coxinha de moranga com rabada e Lombo cremoso com Catupiry, no fim da categoria Entradas / Petiscos.
- Pedido seguinte do dono: o cardápio deve ser **idêntico** ao Goomer, com preços. Migration `20261221130000_iracema_cardapio_precos_ativos_goomer.sql`: Filé Oswaldo Aranha de R$ 139,90 para R$ 119,00 e reativação de Filé Oswaldo Aranha, Filé de Tilápia Empanado, Flor do Norte, Geraldim e Quintal da Jabu (ativos no Goomer). Os outros 58 preços já eram iguais. O Goomer não tem opções ou complementos (todos os produtos têm 1 preço, sem sugestões).
- Disponibilidade no Goomer: horário 00:00 a 23:59 todos os dias; 23 itens (Cervejas, Drinks / Coquetéis, Doses) marcados como 18+. O Teggly não tem campo de restrição de idade.
