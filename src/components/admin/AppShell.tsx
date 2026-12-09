import { useNavigate } from "@tanstack/react-router";
import { useQuery } from "@tanstack/react-query";

import { supabase } from "@/integrations/supabase/client";
import { useShellMode } from "@/hooks/use-media-query";
import { cn } from "@/lib/utils";
import { getTenantBySlug } from "@/lib/tenant";
import { MobileNavigation } from "./MobileNavigation";
import { Onboarding } from "./Onboarding";
import { Sidebar } from "./Sidebar";
import type { AdminTab } from "./nav-items";
import { TegglyLogo } from "@/components/brand/TegglyLogo";

/**
 * Casca do painel: barra inferior no mobile, trilho de ícones no tablet e Sidebar completa
 * no desktop. Sem hambúrguer. O conteúdo de cada página define o próprio container.
 */
export function AppShell({
  slug,
  tenantNome,
  active,
  children,
}: {
  slug: string;
  tenantNome: string;
  active: AdminTab;
  children: React.ReactNode;
}) {
  const navigate = useNavigate();
  const mode = useShellMode();
  // Vitrine (confeitaria etc.): menu enxuto, sem reservas nem agenda.
  const tenantQ = useQuery({
    queryKey: ["tenant", slug],
    queryFn: () => getTenantBySlug(slug),
    staleTime: 5 * 60_000,
  });
  const catalogo = tenantQ.data?.modo_catalogo === true;

  async function signOut() {
    await supabase.auth.signOut();
    navigate({ to: "/$slug/admin/login", params: { slug } });
  }

  return (
    <div className="min-h-screen bg-background">
      {mode !== "bottom" && (
        <Sidebar
          slug={slug}
          tenantNome={tenantNome}
          active={active}
          onSignOut={signOut}
          variant={mode === "rail" ? "rail" : "full"}
          catalogo={catalogo}
        />
      )}

      <div className={cn(mode === "rail" && "pl-[88px]", mode === "full" && "pl-[248px]")}>
        {mode === "bottom" && (
          <header className="flex h-12 items-center gap-2.5 px-4 safe-top">
            <TegglyLogo
              arquivo="Teggly_Symbol_Small_Blue.svg"
              width={27}
              height={24}
              className="h-6 w-auto shrink-0"
            />
            <p className="min-w-0 truncate text-sm font-semibold text-foreground">{tenantNome}</p>
          </header>
        )}

        <main
          className={mode === "bottom" ? "pb-[calc(4.5rem+env(safe-area-inset-bottom))]" : "pb-10"}
        >
          {children}
        </main>
      </div>

      {mode === "bottom" && (
        <MobileNavigation slug={slug} active={active} onSignOut={signOut} catalogo={catalogo} />
      )}
      {!catalogo && <Onboarding slug={slug} />}
    </div>
  );
}
