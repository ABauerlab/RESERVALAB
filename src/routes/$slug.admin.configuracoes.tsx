import { AjudaSecao } from "@/components/admin/AjudaSecao";
import { IaInstagramCard, IaWhatsappCard } from "@/components/admin/IaWhatsapp";
import { MarcaOptIn } from "@/components/admin/MarcaOptIn";
import { PlanoSecao } from "@/components/admin/PlanoSecao";
import { pwaHeadLinks } from "@/lib/pwa-manifest";
import { createFileRoute, useParams } from "@tanstack/react-router";
import { useEffect, useRef, useState } from "react";
import { useMutation, useQueryClient } from "@tanstack/react-query";
import { KeyRound, Loader2, Save } from "lucide-react";
import { toast } from "sonner";
import { Link } from "@tanstack/react-router";

import { supabase } from "@/integrations/supabase/client";
import { useTenantAdmin } from "@/hooks/use-tenant-admin";
import { AdminShell } from "@/components/admin/AdminShell";
import { PageHeader } from "@/components/admin/PageHeader";
import {
  Accordion,
  AccordionContent,
  AccordionItem,
  AccordionTrigger,
} from "@/components/ui/accordion";
import { parseCapacidade } from "@/lib/capacidade";
import { clearTenantCache } from "@/lib/tenant";
import { enviarImagemDaEmpresa } from "@/lib/assets";
import {
  DEFAULT_MENSAGEM_CANCELAMENTO,
  DEFAULT_MENSAGEM_CONFIRMACAO,
  DEFAULT_MENSAGEM_RECONFIRMACAO,
  PLACEHOLDERS,
  PLACEHOLDERS_CANCELAMENTO,
} from "@/lib/confirmacao";
import { TIPO_LABEL, type ReservaTipo } from "@/lib/reservations";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";

export const Route = createFileRoute("/$slug/admin/configuracoes")({
  head: ({ params }) => ({
    meta: [{ title: "Configurações | Teggly" }, { name: "robots", content: "noindex" }],
    links: pwaHeadLinks(`/${params.slug}/admin`, "Admin"),
  }),
  ssr: false,
  component: ConfiguracoesPage,
});

const TODOS_TIPOS: ReservaTipo[] = ["mesa", "aniversario", "evento", "casamento"];

function ConfiguracoesPage() {
  const { slug } = useParams({ from: "/$slug/admin/configuracoes" });
  const admin = useTenantAdmin(slug);
  const tenant = admin.tenant;
  const [enviandoLogo, setEnviandoLogo] = useState(false);
  const arquivoLogo = useRef<HTMLInputElement>(null);
  async function enviarLogo(file: File | undefined) {
    if (!file || !tenant) return;
    setEnviandoLogo(true);
    try {
      setLogoUrl(await enviarImagemDaEmpresa(tenant.id, "icone", file));
    } catch (e) {
      toast.error(e instanceof Error ? e.message : "Não foi possível enviar a foto.");
    } finally {
      setEnviandoLogo(false);
      if (arquivoLogo.current) arquivoLogo.current.value = "";
    }
  }
  const qc = useQueryClient();

  const [nome, setNome] = useState("");
  const [logoUrl, setLogoUrl] = useState("");
  const [endereco, setEndereco] = useState("");
  const [telefone, setTelefone] = useState("");
  const [email, setEmail] = useState("");
  const [whatsapp, setWhatsapp] = useState("");
  const [cor, setCor] = useState("#2563EB");
  const [tipos, setTipos] = useState<ReservaTipo[]>([]);
  const [mensagem, setMensagem] = useState("");
  const [mensagemCancelamento, setMensagemCancelamento] = useState("");
  const [mensagemReconfirmacao, setMensagemReconfirmacao] = useState("");
  const [limiteSemana, setLimiteSemana] = useState("");
  const [limiteFimDeSemana, setLimiteFimDeSemana] = useState("");
  const [limiteSabado, setLimiteSabado] = useState("");
  const [capacidadeDia, setCapacidadeDia] = useState("");
  const [capacidadeHorario, setCapacidadeHorario] = useState("");
  const [pixelFacebook, setPixelFacebook] = useState("");
  const [observacaoArea, setObservacaoArea] = useState("");

  useEffect(() => {
    if (!tenant) return;
    setNome(tenant.nome ?? "");
    setLogoUrl(tenant.logo_url ?? "");
    setEndereco(tenant.endereco ?? "");
    setTelefone(tenant.telefone_contato ?? "");
    setEmail(tenant.email_contato ?? "");
    setWhatsapp(tenant.whatsapp ?? "");
    setCor(tenant.cor_primaria ?? "#2563EB");
    setTipos((tenant.tipos_aceitos ?? []) as ReservaTipo[]);
    setMensagem(tenant.mensagem_confirmacao ?? DEFAULT_MENSAGEM_CONFIRMACAO);
    setMensagemCancelamento(tenant.mensagem_cancelamento ?? DEFAULT_MENSAGEM_CANCELAMENTO);
    setMensagemReconfirmacao(tenant.mensagem_reconfirmacao ?? DEFAULT_MENSAGEM_RECONFIRMACAO);
    setLimiteSemana(tenant.horario_limite_semana?.slice(0, 5) ?? "");
    setLimiteFimDeSemana(tenant.horario_limite_fim_semana?.slice(0, 5) ?? "");
    setLimiteSabado(tenant.horario_limite_sabado?.slice(0, 5) ?? "");
    const cap = tenant as unknown as {
      capacidade_pessoas_dia?: number | null;
      capacidade_pessoas_horario?: number | null;
    };
    setCapacidadeDia(cap.capacidade_pessoas_dia ? String(cap.capacidade_pessoas_dia) : "");
    setCapacidadeHorario(
      cap.capacidade_pessoas_horario ? String(cap.capacidade_pessoas_horario) : "",
    );
    setPixelFacebook(tenant.pixel_facebook_id ?? "");
    setObservacaoArea(tenant.observacao_area ?? "");
  }, [tenant]);

  const salvar = useMutation({
    mutationFn: async () => {
      const { error } = await supabase
        .from("tenants")
        .update({
          nome: nome.trim(),
          logo_url: logoUrl.trim() || null,
          endereco: endereco.trim() || null,
          telefone_contato: telefone.trim() || null,
          email_contato: email.trim() || null,
          whatsapp: whatsapp.trim() || null,
          cor_primaria: cor,
          tipos_aceitos: tipos.length > 0 ? tipos : TODOS_TIPOS,
          mensagem_confirmacao: mensagem.trim() || DEFAULT_MENSAGEM_CONFIRMACAO,
          mensagem_cancelamento: mensagemCancelamento.trim() || DEFAULT_MENSAGEM_CANCELAMENTO,
          mensagem_reconfirmacao: mensagemReconfirmacao.trim() || DEFAULT_MENSAGEM_RECONFIRMACAO,
          horario_limite_semana: limiteSemana || null,
          horario_limite_fim_semana: limiteFimDeSemana || null,
          horario_limite_sabado: limiteSabado || null,
          pixel_facebook_id: pixelFacebook.trim() || null,
          observacao_area: observacaoArea.trim() || null,
          capacidade_pessoas_dia: parseCapacidade(capacidadeDia),
          capacidade_pessoas_horario: parseCapacidade(capacidadeHorario),
        } as never)
        .eq("id", tenant!.id);
      if (error) throw error;
    },
    onSuccess: () => {
      toast.success("Configurações salvas.");
      clearTenantCache(slug);
      qc.invalidateQueries({ queryKey: ["tenant", slug] });
    },
    onError: () => toast.error("Não foi possível salvar."),
  });

  function toggleTipo(t: ReservaTipo) {
    setTipos((cur) => (cur.includes(t) ? cur.filter((x) => x !== t) : [...cur, t]));
  }

  if (!admin.ready) {
    return (
      <div className="flex min-h-screen items-center justify-center bg-background">
        <Loader2 className="h-5 w-5 animate-spin text-muted-foreground" />
      </div>
    );
  }

  const catalogo = tenant?.modo_catalogo === true;

  return (
    <AdminShell slug={slug} tenantNome={tenant?.nome ?? ""} active="configuracoes">
      <div className="mx-auto max-w-4xl px-5 pb-10 pt-6">
        <PageHeader
          title="Configurações"
          description={
            <>
              Estes dados aparecem para o cliente em{" "}
              <span className="font-mono text-foreground">/{slug}</span>.
            </>
          }
        />

        <section className="mt-6 space-y-4 animate-in-up">
          <Accordion
            type="multiple"
            defaultValue={[
              "identidade",
              "reservas",
              ...(typeof window !== "undefined" && window.location.hash === "#plano"
                ? ["plano"]
                : []),
            ]}
            className="space-y-3"
          >
            <AccordionItem
              value="identidade"
              className="rounded-xl border border-border bg-card px-5"
            >
              <AccordionTrigger className="py-4 hover:no-underline">
                <span>
                  <span className="block text-base font-semibold text-foreground">
                    Identidade e contato
                  </span>
                  <span className="mt-0.5 block text-sm font-normal text-muted-foreground">
                    Nome, cor, logo e como o cliente fala com a casa.
                  </span>
                </span>
              </AccordionTrigger>
              <AccordionContent className="space-y-5 pb-5">
                <div className="space-y-4 border-t border-border/60 pt-5 first:border-t-0 first:pt-0">
                  <h3 className="font-semibold">Identidade</h3>
                  <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
                    <div className="space-y-2">
                      <Label className="text-[13px]">Nome do estabelecimento</Label>
                      <Input
                        value={nome}
                        onChange={(e) => setNome(e.target.value)}
                        className="h-11 rounded-md"
                      />
                    </div>
                    <div className="space-y-2">
                      <Label className="text-[13px]">Cor principal</Label>
                      <div className="flex items-center gap-3">
                        <input
                          type="color"
                          value={cor}
                          onChange={(e) => setCor(e.target.value)}
                          className="h-11 w-14 cursor-pointer rounded-md border border-border bg-card p-1"
                        />
                        <Input
                          value={cor}
                          onChange={(e) => setCor(e.target.value)}
                          className="h-11 flex-1 rounded-md font-mono text-sm"
                        />
                      </div>
                    </div>
                  </div>
                  <div className="space-y-2">
                    <Label className="text-[13px]">Logo ou foto da marca</Label>
                    <div className="flex flex-wrap items-center gap-3">
                      <input
                        ref={arquivoLogo}
                        type="file"
                        accept="image/png,image/jpeg,image/webp"
                        className="sr-only"
                        aria-label="Enviar logo"
                        onChange={(e) => void enviarLogo(e.target.files?.[0])}
                      />
                      <Button
                        type="button"
                        variant="outline"
                        disabled={enviandoLogo}
                        onClick={() => arquivoLogo.current?.click()}
                        className="h-11 rounded-md"
                      >
                        {enviandoLogo && <Loader2 className="mr-2 h-4 w-4 animate-spin" />}
                        {logoUrl.trim() ? "Trocar foto" : "Enviar foto"}
                      </Button>
                      {logoUrl.trim() && (
                        <Button
                          type="button"
                          variant="ghost"
                          onClick={() => setLogoUrl("")}
                          className="h-11 rounded-md"
                        >
                          Remover
                        </Button>
                      )}
                    </div>
                    <p className="text-xs text-muted-foreground">
                      Depois de enviar, toque em Salvar no fim da página.
                    </p>
                    {logoUrl.trim() && (
                      <img
                        src={logoUrl}
                        alt={`Logo ${nome}`}
                        className="mt-2 h-14 w-auto rounded-lg object-contain"
                      />
                    )}
                  </div>
                  {tenant && <MarcaOptIn tenantId={tenant.id} />}
                </div>

                <div className="space-y-4 border-t border-border/60 pt-5 first:border-t-0 first:pt-0">
                  <h3 className="font-semibold">Contato</h3>
                  <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
                    <div className="space-y-2">
                      <Label className="text-[13px]">Endereço</Label>
                      <Input
                        value={endereco}
                        onChange={(e) => setEndereco(e.target.value)}
                        className="h-11 rounded-md"
                      />
                    </div>
                    <div className="space-y-2">
                      <Label className="text-[13px]">Telefone</Label>
                      <Input
                        value={telefone}
                        onChange={(e) => setTelefone(e.target.value)}
                        className="h-11 rounded-md"
                      />
                    </div>
                    <div className="space-y-2">
                      <Label className="text-[13px]">E-mail</Label>
                      <Input
                        type="email"
                        value={email}
                        onChange={(e) => setEmail(e.target.value)}
                        className="h-11 rounded-md"
                      />
                    </div>
                    <div className="space-y-2">
                      <Label className="text-[13px]">WhatsApp</Label>
                      <Input
                        value={whatsapp}
                        onChange={(e) => setWhatsapp(e.target.value)}
                        className="h-11 rounded-md"
                      />
                    </div>
                  </div>
                </div>
              </AccordionContent>
            </AccordionItem>
            {!catalogo && (
              <>
                <AccordionItem
                  value="reservas"
                  className="rounded-xl border border-border bg-card px-5"
                >
                  <AccordionTrigger className="py-4 hover:no-underline">
                    <span>
                      <span className="block text-base font-semibold text-foreground">
                        Reservas
                      </span>
                      <span className="mt-0.5 block text-sm font-normal text-muted-foreground">
                        Tipos aceitos, áreas e horário-limite.
                      </span>
                    </span>
                  </AccordionTrigger>
                  <AccordionContent className="space-y-5 pb-5">
                    <div className="space-y-4 border-t border-border/60 pt-5 first:border-t-0 first:pt-0">
                      <h3 className="font-semibold">Tipos de reserva aceitos</h3>
                      <p className="mt-1 text-sm text-muted-foreground">
                        Somente os selecionados aparecem para o cliente.
                      </p>
                      <div className="mt-4 flex flex-wrap gap-2">
                        {TODOS_TIPOS.map((t) => {
                          const on = tipos.includes(t);
                          return (
                            <button
                              key={t}
                              type="button"
                              onClick={() => toggleTipo(t)}
                              className={`h-11 xl:h-9 rounded-full px-4 text-xs font-medium transition-all ${
                                on
                                  ? "bg-primary text-primary-foreground shadow-[var(--shadow-sm)]"
                                  : "bg-muted text-muted-foreground hover:bg-accent"
                              }`}
                            >
                              {TIPO_LABEL[t]}
                            </button>
                          );
                        })}
                      </div>
                    </div>

                    <div className="space-y-4 border-t border-border/60 pt-5 first:border-t-0 first:pt-0">
                      <div>
                        <h3 className="font-semibold">
                          Aviso extra sobre localização (reserva de mesa)
                        </h3>
                        <p className="mt-1 text-sm text-muted-foreground">
                          O cliente não escolhe mais a área. A tela de reserva de mesa já avisa que
                          a localização não é garantida; este texto é opcional e aparece logo abaixo
                          do aviso. A área final continua sendo definida por você no painel.
                        </p>
                      </div>
                      <Textarea
                        value={observacaoArea}
                        onChange={(e) => setObservacaoArea(e.target.value)}
                        placeholder="Ex: Pedidos de local são avaliados conforme a lotação do dia."
                        className="min-h-24 rounded-md text-sm leading-relaxed"
                      />
                    </div>

                    <div className="space-y-4 border-t border-border/60 pt-5 first:border-t-0 first:pt-0">
                      <div>
                        <h3 className="font-semibold">Capacidade da casa</h3>
                        <p className="mt-1 text-sm text-muted-foreground">
                          Quando o limite é atingido, o site de reservas deixa de aceitar novas
                          reservas naquele dia ou horário (reservas feitas por você no painel não
                          são bloqueadas). Deixe em branco para não limitar.
                        </p>
                      </div>
                      <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
                        <div className="space-y-2">
                          <Label htmlFor="cap-dia" className="text-[13px]">
                            Pessoas por dia
                          </Label>
                          <Input
                            id="cap-dia"
                            inputMode="numeric"
                            value={capacidadeDia}
                            onChange={(e) => setCapacidadeDia(e.target.value.replace(/\D/g, ""))}
                            placeholder="Ex.: 120"
                            className="h-11 rounded-md"
                          />
                        </div>
                        <div className="space-y-2">
                          <Label htmlFor="cap-horario" className="text-[13px]">
                            Pessoas por horário
                          </Label>
                          <Input
                            id="cap-horario"
                            inputMode="numeric"
                            value={capacidadeHorario}
                            onChange={(e) =>
                              setCapacidadeHorario(e.target.value.replace(/\D/g, ""))
                            }
                            placeholder="Ex.: 40"
                            className="h-11 rounded-md"
                          />
                        </div>
                      </div>
                    </div>

                    <div className="space-y-4 border-t border-border/60 pt-5 first:border-t-0 first:pt-0">
                      <div>
                        <h3 className="font-semibold">Horário-limite para reservas</h3>
                        <p className="mt-1 text-sm text-muted-foreground">
                          Último horário aceito para mesa/aniversário (capacidade normal, até 30
                          pessoas). Deixe em branco para não aplicar corte, além do horário de
                          fechamento padrão.
                        </p>
                      </div>
                      <div className="grid grid-cols-1 gap-4 sm:grid-cols-3">
                        <div className="space-y-2">
                          <Label className="text-[13px]">Dias de semana (seg–sex)</Label>
                          <Input
                            type="time"
                            value={limiteSemana}
                            onChange={(e) => setLimiteSemana(e.target.value)}
                            className="h-11 rounded-md"
                          />
                        </div>
                        <div className="space-y-2">
                          <Label className="text-[13px]">Fim de semana (sáb–dom)</Label>
                          <Input
                            type="time"
                            value={limiteFimDeSemana}
                            onChange={(e) => setLimiteFimDeSemana(e.target.value)}
                            className="h-11 rounded-md"
                          />
                        </div>
                        <div className="space-y-2">
                          <Label className="text-[13px]">Só sábado</Label>
                          <Input
                            type="time"
                            value={limiteSabado}
                            onChange={(e) => setLimiteSabado(e.target.value)}
                            className="h-11 rounded-md"
                          />
                          <p className="text-xs text-muted-foreground">
                            Se preenchido, vale no lugar do fim de semana aos sábados.
                          </p>
                        </div>
                      </div>
                    </div>
                  </AccordionContent>
                </AccordionItem>
                <AccordionItem
                  value="mensagens"
                  className="rounded-xl border border-border bg-card px-5"
                >
                  <AccordionTrigger className="py-4 hover:no-underline">
                    <span>
                      <span className="block text-base font-semibold text-foreground">
                        Mensagens de WhatsApp
                      </span>
                      <span className="mt-0.5 block text-sm font-normal text-muted-foreground">
                        Confirmação, cancelamento e reconfirmação.
                      </span>
                    </span>
                  </AccordionTrigger>
                  <AccordionContent className="space-y-5 pb-5">
                    <div className="space-y-4 border-t border-border/60 pt-5 first:border-t-0 first:pt-0">
                      <h3 className="font-semibold">Mensagem de confirmação (WhatsApp)</h3>
                      <p className="text-sm text-muted-foreground">
                        Texto enviado ao cliente ao confirmar a reserva. Sem emoji, apenas texto.
                      </p>
                      <Textarea
                        value={mensagem}
                        onChange={(e) => setMensagem(e.target.value)}
                        className="min-h-56 rounded-md font-mono text-[13px] leading-relaxed"
                      />
                      <div className="flex flex-wrap gap-1.5">
                        {PLACEHOLDERS.map((p) => (
                          <button
                            key={p.token}
                            type="button"
                            onClick={() => setMensagem((m) => `${m}${p.token}`)}
                            title={p.descricao}
                            className="inline-flex min-h-11 items-center rounded-md bg-muted px-3 font-mono text-xs text-muted-foreground lg:min-h-0 lg:px-2 lg:py-1 transition-colors hover:bg-accent hover:text-foreground"
                          >
                            {p.token}
                          </button>
                        ))}
                      </div>
                      <button
                        type="button"
                        onClick={() => setMensagem(DEFAULT_MENSAGEM_CONFIRMACAO)}
                        className="inline-flex min-h-11 items-center text-xs text-muted-foreground underline-offset-4 hover:text-foreground hover:underline lg:min-h-0"
                      >
                        Restaurar mensagem padrão
                      </button>
                    </div>

                    <div className="space-y-4 border-t border-border/60 pt-5 first:border-t-0 first:pt-0">
                      <h3 className="font-semibold">Mensagem de cancelamento (WhatsApp)</h3>
                      <p className="text-sm text-muted-foreground">
                        Texto enviado ao cliente quando uma reserva é cancelada pelo painel. Sempre
                        inclui um link para o cliente fazer uma nova reserva.
                      </p>
                      <Textarea
                        value={mensagemCancelamento}
                        onChange={(e) => setMensagemCancelamento(e.target.value)}
                        className="min-h-56 rounded-md font-mono text-[13px] leading-relaxed"
                      />
                      <div className="flex flex-wrap gap-1.5">
                        {PLACEHOLDERS_CANCELAMENTO.map((p) => (
                          <button
                            key={p.token}
                            type="button"
                            onClick={() => setMensagemCancelamento((m) => `${m}${p.token}`)}
                            title={p.descricao}
                            className="inline-flex min-h-11 items-center rounded-md bg-muted px-3 font-mono text-xs text-muted-foreground lg:min-h-0 lg:px-2 lg:py-1 transition-colors hover:bg-accent hover:text-foreground"
                          >
                            {p.token}
                          </button>
                        ))}
                      </div>
                      <button
                        type="button"
                        onClick={() => setMensagemCancelamento(DEFAULT_MENSAGEM_CANCELAMENTO)}
                        className="inline-flex min-h-11 items-center text-xs text-muted-foreground underline-offset-4 hover:text-foreground hover:underline lg:min-h-0"
                      >
                        Restaurar mensagem padrão
                      </button>
                    </div>

                    <div className="space-y-4 border-t border-border/60 pt-5 first:border-t-0 first:pt-0">
                      <div>
                        <h3 className="font-semibold">Mensagem de reconfirmação (WhatsApp)</h3>
                        <p className="text-sm text-muted-foreground">
                          Texto enviado ao clicar em "Reconfirmar + WhatsApp" numa reserva já
                          confirmada — use perto do dia do evento para reduzir faltas, pedindo que o
                          cliente confirme presença de novo.
                        </p>
                      </div>
                      <Textarea
                        value={mensagemReconfirmacao}
                        onChange={(e) => setMensagemReconfirmacao(e.target.value)}
                        className="min-h-56 rounded-md font-mono text-[13px] leading-relaxed"
                      />
                      <div className="flex flex-wrap gap-1.5">
                        {PLACEHOLDERS.map((p) => (
                          <button
                            key={p.token}
                            type="button"
                            onClick={() => setMensagemReconfirmacao((m) => `${m}${p.token}`)}
                            title={p.descricao}
                            className="inline-flex min-h-11 items-center rounded-md bg-muted px-3 font-mono text-xs text-muted-foreground lg:min-h-0 lg:px-2 lg:py-1 transition-colors hover:bg-accent hover:text-foreground"
                          >
                            {p.token}
                          </button>
                        ))}
                      </div>
                      <button
                        type="button"
                        onClick={() => setMensagemReconfirmacao(DEFAULT_MENSAGEM_RECONFIRMACAO)}
                        className="inline-flex min-h-11 items-center text-xs text-muted-foreground underline-offset-4 hover:text-foreground hover:underline lg:min-h-0"
                      >
                        Restaurar mensagem padrão
                      </button>
                    </div>
                  </AccordionContent>
                </AccordionItem>
                <AccordionItem
                  value="marketing"
                  className="rounded-xl border border-border bg-card px-5"
                >
                  <AccordionTrigger className="py-4 hover:no-underline">
                    <span>
                      <span className="block text-base font-semibold text-foreground">
                        Marketing
                      </span>
                      <span className="mt-0.5 block text-sm font-normal text-muted-foreground">
                        Pixel do Meta para medir anúncios.
                      </span>
                    </span>
                  </AccordionTrigger>
                  <AccordionContent className="space-y-5 pb-5">
                    <div className="space-y-4 border-t border-border/60 pt-5 first:border-t-0 first:pt-0">
                      <div>
                        <h3 className="font-semibold">Pixel do Meta (Facebook/Instagram Ads)</h3>
                        <p className="mt-1 text-sm text-muted-foreground">
                          ID do pixel para medir conversões dos anúncios. Quando preenchido, a
                          página desta empresa passa a registrar PageView, um clique por tipo de
                          reserva (Click_Reserva_Mesa, Click_Reserva_Aniversario,
                          Click_Reserva_Evento, Click_Reserva_Casamento) e o evento Lead ao enviar
                          uma reserva. Deixe em branco para não carregar nenhum pixel nesta empresa.
                        </p>
                      </div>
                      <Input
                        value={pixelFacebook}
                        onChange={(e) => setPixelFacebook(e.target.value.replace(/\D/g, ""))}
                        placeholder="Ex: 831333738696755"
                        inputMode="numeric"
                        className="h-11 rounded-md font-mono"
                      />
                    </div>
                  </AccordionContent>
                </AccordionItem>
                <AccordionItem
                  value="plano"
                  id="plano"
                  className="rounded-xl border border-border bg-card px-5"
                >
                  <AccordionTrigger className="py-4 hover:no-underline">
                    <span>
                      <span className="block text-base font-semibold text-foreground">
                        Seu plano
                      </span>
                      <span className="mt-0.5 block text-sm font-normal text-muted-foreground">
                        Plano atual, reservas do mês e comparação.
                      </span>
                    </span>
                  </AccordionTrigger>
                  <AccordionContent className="pb-5">
                    <PlanoSecao
                      ready={admin.ready}
                      tenantId={tenant?.id ?? null}
                      tenantNome={tenant?.nome ?? ""}
                    />
                  </AccordionContent>
                </AccordionItem>

                <AccordionItem
                  value="ia-whatsapp"
                  id="ia-whatsapp"
                  className="rounded-xl border border-border bg-card px-5"
                >
                  <AccordionTrigger className="py-4 hover:no-underline">
                    <span>
                      <span className="block text-base font-semibold text-foreground">
                        Atendente de WhatsApp
                      </span>
                      <span className="mt-0.5 block text-sm font-normal text-muted-foreground">
                        Ligar, desligar ou pausar uma conversa.
                      </span>
                    </span>
                  </AccordionTrigger>
                  <AccordionContent className="pb-5">
                    <IaWhatsappCard slug={slug} />
                  </AccordionContent>
                </AccordionItem>

                <AccordionItem
                  value="ia-instagram"
                  id="ia-instagram"
                  className="rounded-xl border border-border bg-card px-5"
                >
                  <AccordionTrigger className="py-4 hover:no-underline">
                    <span>
                      <span className="block text-base font-semibold text-foreground">
                        Atendente do Instagram
                      </span>
                      <span className="mt-0.5 block text-sm font-normal text-muted-foreground">
                        Ligar, desligar ou pausar uma conversa do Direct.
                      </span>
                    </span>
                  </AccordionTrigger>
                  <AccordionContent className="pb-5">
                    <IaInstagramCard slug={slug} />
                  </AccordionContent>
                </AccordionItem>

                <AccordionItem
                  value="ajuda"
                  className="rounded-xl border border-border bg-card px-5"
                >
                  <AccordionTrigger className="py-4 hover:no-underline">
                    <span>
                      <span className="block text-base font-semibold text-foreground">Ajuda</span>
                      <span className="mt-0.5 block text-sm font-normal text-muted-foreground">
                        Refazer o passo a passo e falar com a gente.
                      </span>
                    </span>
                  </AccordionTrigger>
                  <AccordionContent className="pb-5">
                    <AjudaSecao />
                  </AccordionContent>
                </AccordionItem>
              </>
            )}

            <AccordionItem
              value="seguranca"
              className="rounded-xl border border-border bg-card px-5"
            >
              <AccordionTrigger className="py-4 hover:no-underline">
                <span>
                  <span className="block text-base font-semibold text-foreground">Segurança</span>
                  <span className="mt-0.5 block text-sm font-normal text-muted-foreground">
                    Senha de acesso ao painel.
                  </span>
                </span>
              </AccordionTrigger>
              <AccordionContent className="space-y-5 pb-5">
                <div className="space-y-4 border-t border-border/60 pt-5 first:border-t-0 first:pt-0">
                  <h3 className="font-semibold">Segurança</h3>
                  <p className="mt-1 text-sm text-muted-foreground">
                    Altere a senha de acesso a este painel.
                  </p>
                  <Link
                    to="/$slug/admin/trocar-senha"
                    params={{ slug }}
                    className="mt-4 inline-flex h-11 items-center gap-2 rounded-md border border-border px-4 text-sm font-medium transition-colors hover:bg-accent"
                  >
                    <KeyRound className="h-4 w-4" /> Alterar senha
                  </Link>
                </div>
              </AccordionContent>
            </AccordionItem>
          </Accordion>

          <Button
            onClick={() => salvar.mutate()}
            disabled={salvar.isPending || nome.trim().length < 2}
            className="h-12 w-full rounded-md bg-primary text-primary-foreground hover:bg-blue-700"
          >
            {salvar.isPending ? (
              <Loader2 className="mr-2 h-4 w-4 animate-spin" />
            ) : (
              <Save className="mr-2 h-4 w-4" />
            )}
            Salvar configurações
          </Button>
        </section>
      </div>
    </AdminShell>
  );
}
