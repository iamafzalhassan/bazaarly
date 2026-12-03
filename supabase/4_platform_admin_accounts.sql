create or replace function public.admin_admins() returns table (user_id uuid, email text, added_at timestamptz) language plpgsql stable security definer set search_path = public as $$
begin
  perform public.require_platform_admin();
  return query
  select pa.user_id, u.email::text, pa.created_at
  from public.platform_admins pa
  join auth.users u on u.id = pa.user_id
  order by lower(u.email);
end;
$$;

create or replace function public.admin_add_admin(p_email text) returns void language plpgsql security definer set search_path = public as $$
declare
  found_id uuid;
begin
  perform public.require_platform_admin();
  select id into found_id from auth.users where lower(email) = lower(trim(p_email));
  if found_id is null then
    raise exception 'No account uses that email. Create it first in Supabase under Authentication, Add user.' using errcode = 'P0002';
  end if;
  if exists (select 1 from public.records r where r.shop_id = found_id) or exists (select 1 from public.devices d where d.shop_id = found_id) or exists (select 1 from public.shop_accounts a where a.shop_id = found_id) then
    raise exception 'That email belongs to a shop. Use a separate email for admins.' using errcode = '22023';
  end if;
  insert into public.platform_admins (user_id) values (found_id) on conflict (user_id) do nothing;
end;
$$;

create or replace function public.admin_remove_admin(p_user uuid) returns void language plpgsql security definer set search_path = public as $$
begin
  perform public.require_platform_admin();
  if p_user = auth.uid() then
    raise exception 'You cannot remove yourself. Ask another admin to do it.' using errcode = '22023';
  end if;
  delete from public.platform_admins where user_id = p_user;
end;
$$;

revoke all on function public.admin_admins() from public, anon;
revoke all on function public.admin_add_admin(text) from public, anon;
revoke all on function public.admin_remove_admin(uuid) from public, anon;
grant execute on function public.admin_admins() to authenticated;
grant execute on function public.admin_add_admin(text) to authenticated;
grant execute on function public.admin_remove_admin(uuid) to authenticated;
