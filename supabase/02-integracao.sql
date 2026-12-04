-- Emprega Já: ajustes para o site (rodar depois do schema.sql). Pode rodar de novo.

-- Perfil completo do dono (cursos, cartas, metas etc.), só o dono lê (RLS já existente)
alter table public.candidatos add column if not exists dados jsonb;
alter table public.empresas add column if not exists dados jsonb;

-- Trocar a própria foto/logo exige poder ler o próprio arquivo
drop policy if exists "ler arquivo publico proprio" on storage.objects;
create policy "ler arquivo publico proprio" on storage.objects for select to authenticated
  using (bucket_id = 'publico' and (storage.foldername(name))[1] = auth.uid()::text);

-- Apagar a própria conta (LGPD): remove o usuário e, em cascata, perfil, vagas, candidaturas e conversas
create or replace function public.apagar_minha_conta() returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'sem login'; end if;
  delete from auth.users where id = auth.uid();
end $$;
revoke all on function public.apagar_minha_conta() from public, anon;
grant execute on function public.apagar_minha_conta() to authenticated;

revoke all on function public.contato_candidato(uuid, uuid) from public, anon;
grant execute on function public.contato_candidato(uuid, uuid) to authenticated;
