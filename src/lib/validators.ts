const EMAIL_REGEX = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
const SLUG_REGEX = /^[a-z0-9][a-z0-9-]{1,40}$/;

export function slugify(v: string): string {
  return String(v ?? "")
    .toLowerCase()
    .trim()
    .replace(/[^a-z0-9-]/g, "-");
}

export function isValidSlug(slug: string): boolean {
  return SLUG_REGEX.test(slug);
}

export function isValidEmail(email: string | null | undefined): boolean {
  return EMAIL_REGEX.test(email ?? "");
}

export function isValidNome(nome: string | null | undefined): boolean {
  return !!nome && nome.trim().length >= 2;
}

export function isValidSenha(senha: string | null | undefined): boolean {
  return !!senha && senha.length >= 6;
}

/**
 * Login do painel: aceita e-mail ou celular. Celular (10 a 13 digitos, com ou sem DDI/mascara)
 * vira o e-mail tecnico `<DDD+numero>@tel.teggly.com.br`, sem o 55, que e como o acesso foi criado.
 */
export function loginParaEmail(valor: string): string {
  const v = valor.trim().toLowerCase();
  if (v.includes("@")) return v;
  let d = v.replace(/\D/g, "");
  if (d.length >= 12 && d.startsWith("55")) d = d.slice(2);
  return d.length >= 10 && d.length <= 11 ? `${d}@tel.teggly.com.br` : v;
}
