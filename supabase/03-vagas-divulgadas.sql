-- Emprega Já: vagas reais divulgadas pela equipe (sem cadastro da empresa). Pode rodar de novo.
alter table public.vagas add column if not exists divulgada boolean not null default false;
alter table public.vagas add column if not exists como_candidatar text check (char_length(coalesce(como_candidatar,'')) <= 500);
alter table public.vagas add column if not exists fonte text check (char_length(coalesce(fonte,'')) <= 200);

-- Quem pode divulgar vagas de outras empresas (só entra aqui pelo SQL Editor)
create table if not exists public.admins (user_id uuid primary key references auth.users on delete cascade);
alter table public.admins enable row level security;
drop policy if exists "admin proprio" on public.admins;
create policy "admin proprio" on public.admins for select using (user_id = auth.uid());

drop policy if exists "vagas da empresa" on public.vagas;
create policy "vagas da empresa" on public.vagas for insert with check (
  empresa_id = auth.uid() and exists (select 1 from public.empresas e where e.user_id = auth.uid())
  and (not divulgada or exists (select 1 from public.admins a where a.user_id = auth.uid())));
drop policy if exists "vagas editar" on public.vagas;
create policy "vagas editar" on public.vagas for update using (empresa_id = auth.uid()) with check (
  empresa_id = auth.uid() and (not divulgada or exists (select 1 from public.admins a where a.user_id = auth.uid())));
