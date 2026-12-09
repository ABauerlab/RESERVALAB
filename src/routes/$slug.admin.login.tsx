import { pwaHeadLinks } from "@/lib/pwa-manifest";
import { createFileRoute, Link, useNavigate, useParams } from "@tanstack/react-router";
import { useEffect, useState } from "react";
import { Loader2 } from "lucide-react";
import { toast } from "sonner";

import { supabase } from "@/integrations/supabase/client";
import { getTenantBySlug } from "@/lib/tenant";
import { loginParaEmail } from "@/lib/validators";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Checkbox } from "@/components/ui/checkbox";
import { TegglyLogo } from "@/components/brand/TegglyLogo";

export const Route = createFileRoute("/$slug/admin/login")({
  head: ({ params }) => ({
    meta: [{ title: "Admin | Teggly" }, { name: "robots", content: "noindex" }],
    links: pwaHeadLinks(`/${params.slug}/admin`, "Admin"),
  }),
  ssr: false,
  component: AdminLogin,
});

function AdminLogin() {
  const { slug } = useParams({ from: "/$slug/admin/login" });
  const navigate = useNavigate();
  const [email, setEmail] = useState("");
  const [senha, setSenha] = useState("");
  const [manter, setManter] = useState(true);
  const [loading, setLoading] = useState(false);

  /** Encaminha para troca de senha ou painel, validando o vínculo com a empresa. */
  async function encaminhar(userId: string, mustChange: boolean) {
    if (mustChange) {
      navigate({ to: "/$slug/admin/trocar-senha", params: { slug } });
      return;
    }
    const tenant = await getTenantBySlug(slug);
    if (!tenant) {
      toast.error("Empresa não encontrada.");
      await supabase.auth.signOut();
      return;
    }
    const { data: allowed, error } = await supabase.rpc("has_tenant_role", {
      _user_id: userId,
      _tenant_id: tenant.id,
    });
    if (error) {
      // Erro de verificação (ex.: Supabase mal configurado) NÃO é a mesma
      // coisa que "login não pertence à empresa" — não desloga o usuário.
      console.error("[admin/login] Falha ao verificar permissão:", error.message);
      toast.error("Não foi possível verificar seu acesso agora. Tente novamente em instantes.");
      return;
    }
    if (!allowed) {
      await supabase.auth.signOut();
      toast.error("Este login não pertence a esta empresa.");
      return;
    }
    navigate({ to: "/$slug/admin", params: { slug } });
  }

  useEffect(() => {
    supabase.auth.getSession().then(({ data }) => {
      if (!data.session) return;
      void encaminhar(
        data.session.user.id,
        data.session.user.user_metadata?.must_change_password === true,
      );
    });
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [slug]);

  async function onSubmit(e: React.FormEvent) {
    e.preventDefault();
    if (loading) return;
    setLoading(true);

    const { data: signIn, error } = await supabase.auth.signInWithPassword({
      email: loginParaEmail(email),
      password: senha,
    });
    if (error || !signIn.session) {
      setLoading(false);
      toast.error("E-mail ou senha inválidos.");
      return;
    }
    void manter;
    await encaminhar(
      signIn.session.user.id,
      signIn.session.user.user_metadata?.must_change_password === true,
    );
    setLoading(false);
  }

  return (
    <main className="flex min-h-screen items-center justify-center bg-background px-5 safe-top safe-bottom">
      <div className="w-full max-w-sm animate-in-up">
        <div className="mb-10 text-center">
          <TegglyLogo width={134} height={32} className="mx-auto h-8 w-auto" />
          <p className="mt-1 text-xs text-muted-foreground">Painel administrativo</p>
        </div>

        <div className="rounded-lg border border-border bg-card p-6 shadow-[var(--shadow-md)]">
          <h1 className="font-serif text-3xl tracking-tight">Entrar</h1>
          <p className="mt-1 text-sm text-muted-foreground">Acesse o painel de reservas.</p>

          <form onSubmit={onSubmit} className="mt-6 space-y-4">
            <div className="space-y-2">
              <Label className="text-[13px]">E-mail ou celular</Label>
              <Input
                type="text"
                inputMode="email"
                value={email}
                onChange={(e) => setEmail(e.target.value)}
                placeholder="voce@empresa.com ou (31) 99999-9999"
                autoComplete="username"
                autoCapitalize="none"
                required
                className="h-12 rounded-md"
              />
            </div>
            <div className="space-y-2">
              <Label className="text-[13px]">Senha</Label>
              <Input
                type="password"
                value={senha}
                onChange={(e) => setSenha(e.target.value)}
                autoComplete="current-password"
                required
                minLength={6}
                className="h-12 rounded-md"
              />
            </div>

            <label className="flex min-h-11 cursor-pointer items-center gap-2.5 text-sm text-muted-foreground">
              <Checkbox checked={manter} onCheckedChange={(v) => setManter(v === true)} />
              Manter conectado neste dispositivo
            </label>

            <Button
              type="submit"
              disabled={loading}
              className="h-12 w-full rounded-md bg-primary text-primary-foreground hover:bg-blue-700"
            >
              {loading ? <Loader2 className="h-4 w-4 animate-spin" /> : "Entrar"}
            </Button>
          </form>

          <p className="mt-5 text-center text-xs text-muted-foreground">
            Precisa de acesso? Fale com o administrador master.
          </p>
        </div>
      </div>
    </main>
  );
}
