-- Emprega Já: estrutura do banco (Supabase / Postgres)
-- Rodar uma vez no SQL Editor do projeto. Pode rodar de novo sem quebrar (usa "if not exists").

create extension if not exists pgcrypto;

-- Tipo de conta de cada usuário (candidato ou empresa)
create table if not exists public.contas (
  id uuid primary key references auth.users on delete cascade,
  tipo text not null check (tipo in ('cand','emp')),
  criado_em timestamptz not null default now()
);

create or replace function public.nova_conta() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.contas (id, tipo)
  values (new.id, coalesce(new.raw_user_meta_data->>'tipo', 'cand'))
  on conflict (id) do nothing;
  return new;
end $$;

drop trigger if exists ao_criar_usuario on auth.users;
create trigger ao_criar_usuario after insert on auth.users
for each row execute function public.nova_conta();

-- Candidatos (dados completos: só o dono vê)
create table if not exists public.candidatos (
  user_id uuid primary key references auth.users on delete cascade,
  nome text not null,
  cidade text not null,
  bairro text, telefone text, email text, instagram text, nascimento date,
  cargo text, tipo_busca text default 'Os dois',
  areas text[] not null default '{}',
  resumo text, metas text, experiencia_nivel text,
  experiencias jsonb not null default '[]',
  escolaridade text,
  cursos jsonb not null default '[]',
  habilidades text[] not null default '{}',
  idiomas text, cnh text[] not null default '{}', disponibilidade text[] not null default '{}',
  pretensao text, observacoes text,
  foto_path text,
  cartas jsonb not null default '[]',
  compartilhar_contato boolean not null default false,
  alerta jsonb,
  plano text, plano_ate timestamptz,
  consentimento_em timestamptz not null default now(),
  atualizado_em timestamptz not null default now()
);

-- Empresas (dados completos: só o dono vê)
create table if not exists public.empresas (
  user_id uuid primary key references auth.users on delete cascade,
  nome text not null,
  razao_social text, documento text, ramo text, porte text,
  cidade text not null, endereco text, telefone text, email text, site text, horario text,
  sobre text, beneficios text[] not null default '{}',
  qtd_contratar text, prazo text, perfil_ideal text, metas text, observacoes text,
  logo_path text, fotos jsonb not null default '[]',
  plano text, plano_ate timestamptz,
  primeira_vaga_usada boolean not null default false,
  consentimento_em timestamptz not null default now(),
  atualizado_em timestamptz not null default now()
);

-- Vagas e bicos
create table if not exists public.vagas (
  id uuid primary key default gen_random_uuid(),
  empresa_id uuid not null references auth.users on delete cascade,
  tipo text not null check (tipo in ('job','bico')),
  titulo text not null check (char_length(titulo) between 2 and 120),
  anunciante text not null,
  area text, cidade text not null,
  salario text, contrato text,
  valor text, unidade text, quando text,
  descricao text check (char_length(coalesce(descricao,'')) <= 2000),
  destaque_ate timestamptz,
  expira_em timestamptz not null default now() + interval '30 days',
  status text not null default 'ativa' check (status in ('ativa','pausada','encerrada')),
  criado_em timestamptz not null default now()
);
create index if not exists vagas_ativas on public.vagas (status, expira_em desc);

-- Candidaturas
create table if not exists public.candidaturas (
  id uuid primary key default gen_random_uuid(),
  vaga_id uuid not null references public.vagas on delete cascade,
  candidato_id uuid not null references auth.users on delete cascade,
  compartilhou_contato boolean not null default false,
  status text not null default 'enviada' check (status in ('enviada','vista','entrevista','recusada','contratado')),
  criado_em timestamptz not null default now(),
  unique (vaga_id, candidato_id)
);

-- Conversas e mensagens (chat)
create table if not exists public.conversas (
  id uuid primary key default gen_random_uuid(),
  vaga_id uuid references public.vagas on delete set null,
  candidato_id uuid not null references auth.users on delete cascade,
  empresa_id uuid not null references auth.users on delete cascade,
  criado_em timestamptz not null default now(),
  unique (vaga_id, candidato_id, empresa_id)
);
create table if not exists public.mensagens (
  id bigint generated always as identity primary key,
  conversa_id uuid not null references public.conversas on delete cascade,
  autor_id uuid not null references auth.users on delete cascade,
  texto text not null check (char_length(texto) between 1 and 2000),
  criado_em timestamptz not null default now()
);
create index if not exists mensagens_conversa on public.mensagens (conversa_id, criado_em);

-- Serviços oferecidos por quem faz bico
create table if not exists public.servicos (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users on delete cascade,
  nome text not null, servico text not null, cidade text not null, preco text,
  criado_em timestamptz not null default now()
);

-- Vagas salvas
create table if not exists public.salvas (
  user_id uuid not null references auth.users on delete cascade,
  vaga_id uuid not null references public.vagas on delete cascade,
  primary key (user_id, vaga_id)
);

-- ===== Segurança (RLS): cada um só mexe no que é seu =====
alter table public.contas enable row level security;
alter table public.candidatos enable row level security;
alter table public.empresas enable row level security;
alter table public.vagas enable row level security;
alter table public.candidaturas enable row level security;
alter table public.conversas enable row level security;
alter table public.mensagens enable row level security;
alter table public.servicos enable row level security;
alter table public.salvas enable row level security;

drop policy if exists "conta propria" on public.contas;
create policy "conta propria" on public.contas for select using (id = auth.uid());

drop policy if exists "candidato dono" on public.candidatos;
create policy "candidato dono" on public.candidatos for all using (user_id = auth.uid()) with check (user_id = auth.uid());

drop policy if exists "empresa dona" on public.empresas;
create policy "empresa dona" on public.empresas for all using (user_id = auth.uid()) with check (user_id = auth.uid());

drop policy if exists "vagas publicas" on public.vagas;
create policy "vagas publicas" on public.vagas for select using ((status = 'ativa' and expira_em > now()) or empresa_id = auth.uid());
drop policy if exists "vagas da empresa" on public.vagas;
create policy "vagas da empresa" on public.vagas for insert with check (empresa_id = auth.uid() and exists (select 1 from public.empresas e where e.user_id = auth.uid()));
drop policy if exists "vagas editar" on public.vagas;
create policy "vagas editar" on public.vagas for update using (empresa_id = auth.uid()) with check (empresa_id = auth.uid());
drop policy if exists "vagas apagar" on public.vagas;
create policy "vagas apagar" on public.vagas for delete using (empresa_id = auth.uid());

drop policy if exists "candidatura propria" on public.candidaturas;
create policy "candidatura propria" on public.candidaturas for select using (
  candidato_id = auth.uid() or exists (select 1 from public.vagas v where v.id = vaga_id and v.empresa_id = auth.uid()));
drop policy if exists "candidatar" on public.candidaturas;
create policy "candidatar" on public.candidaturas for insert with check (
  candidato_id = auth.uid() and exists (select 1 from public.candidatos c where c.user_id = auth.uid()));
drop policy if exists "empresa muda status" on public.candidaturas;
create policy "empresa muda status" on public.candidaturas for update using (
  exists (select 1 from public.vagas v where v.id = vaga_id and v.empresa_id = auth.uid()));

drop policy if exists "conversa participantes" on public.conversas;
create policy "conversa participantes" on public.conversas for select using (auth.uid() in (candidato_id, empresa_id));
drop policy if exists "abrir conversa" on public.conversas;
create policy "abrir conversa" on public.conversas for insert with check (auth.uid() in (candidato_id, empresa_id));

drop policy if exists "ler mensagens" on public.mensagens;
create policy "ler mensagens" on public.mensagens for select using (
  exists (select 1 from public.conversas c where c.id = conversa_id and auth.uid() in (c.candidato_id, c.empresa_id)));
drop policy if exists "enviar mensagem" on public.mensagens;
create policy "enviar mensagem" on public.mensagens for insert with check (
  autor_id = auth.uid() and exists (select 1 from public.conversas c where c.id = conversa_id and auth.uid() in (c.candidato_id, c.empresa_id)));

drop policy if exists "servicos publicos" on public.servicos;
create policy "servicos publicos" on public.servicos for select using (auth.role() = 'authenticated');
drop policy if exists "servico dono" on public.servicos;
create policy "servico dono" on public.servicos for all using (user_id = auth.uid()) with check (user_id = auth.uid());

drop policy if exists "salvas dono" on public.salvas;
create policy "salvas dono" on public.salvas for all using (user_id = auth.uid()) with check (user_id = auth.uid());

-- ===== Vistas públicas: só os campos que podem aparecer para os outros =====
-- Sem telefone, e-mail, endereço, documento nem data de nascimento.
create or replace view public.candidatos_publicos with (security_invoker = false) as
  select user_id, nome, cidade, cargo, areas, resumo, habilidades, experiencia_nivel, escolaridade, foto_path,
         case when plano_ate > now() then plano end as plano
  from public.candidatos;
revoke all on public.candidatos_publicos from anon;
grant select on public.candidatos_publicos to authenticated;

create or replace view public.empresas_publicas with (security_invoker = false) as
  select user_id, nome, ramo, porte, cidade, sobre, beneficios, horario, site, logo_path
  from public.empresas;
grant select on public.empresas_publicas to anon, authenticated;

-- Contato do candidato só para a empresa da vaga, e só se ele permitiu
create or replace function public.contato_candidato(p_vaga uuid, p_candidato uuid)
returns table (telefone text, email text) language sql security definer set search_path = public as $$
  select c.telefone, c.email
  from public.candidaturas a
  join public.vagas v on v.id = a.vaga_id
  join public.candidatos c on c.user_id = a.candidato_id
  where a.vaga_id = p_vaga and a.candidato_id = p_candidato
    and v.empresa_id = auth.uid() and a.compartilhou_contato;
$$;

-- Chat em tempo real
do $$ begin
  alter publication supabase_realtime add table public.mensagens;
exception when duplicate_object then null; end $$;

-- ===== Arquivos (fotos, logos, cartas) =====
insert into storage.buckets (id, name, public) values ('publico', 'publico', true) on conflict (id) do nothing;
insert into storage.buckets (id, name, public) values ('privado', 'privado', false) on conflict (id) do nothing;

drop policy if exists "enviar arquivo proprio" on storage.objects;
create policy "enviar arquivo proprio" on storage.objects for insert to authenticated
  with check (bucket_id in ('publico','privado') and (storage.foldername(name))[1] = auth.uid()::text);
drop policy if exists "trocar arquivo proprio" on storage.objects;
create policy "trocar arquivo proprio" on storage.objects for update to authenticated
  using (bucket_id in ('publico','privado') and (storage.foldername(name))[1] = auth.uid()::text);
drop policy if exists "apagar arquivo proprio" on storage.objects;
create policy "apagar arquivo proprio" on storage.objects for delete to authenticated
  using (bucket_id in ('publico','privado') and (storage.foldername(name))[1] = auth.uid()::text);
drop policy if exists "ler arquivo privado proprio" on storage.objects;
create policy "ler arquivo privado proprio" on storage.objects for select to authenticated
  using (bucket_id = 'privado' and (storage.foldername(name))[1] = auth.uid()::text);
