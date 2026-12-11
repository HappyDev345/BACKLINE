-- Only the avatar-upload Edge Function (service role) may set a profile's
-- avatar_url. Without this, the "own profile update" policy lets a signed-in
-- user write any URL directly through the API, skipping the quarantine and
-- re-encoding pipeline and allowing external tracking or unreviewed images.
--
-- Signed-in users may still clear their avatar by setting it to ''.
-- Service-role requests and direct database sessions (no JWT role) are
-- unaffected. Existing avatar_url values are not changed.

create or replace function security.protect_profile_avatar_url()
returns trigger
language plpgsql
set search_path = pg_catalog, public
as $$
begin
  if new.avatar_url is distinct from old.avatar_url
    and coalesce(auth.role(), '') in ('anon', 'authenticated')
    and coalesce(new.avatar_url, '') <> '' then
    raise exception using
      errcode = '42501',
      message = 'Profile images can only be changed through the avatar upload.';
  end if;
  return new;
end;
$$;
revoke all on function security.protect_profile_avatar_url() from public, anon, authenticated;

drop trigger if exists protect_profile_avatar_url on public.profiles;
create trigger protect_profile_avatar_url
  before update of avatar_url on public.profiles
  for each row execute function security.protect_profile_avatar_url();
