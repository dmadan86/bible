-- Lets readers delete their own account from the app. The app holds no key
-- that could delete anyone, so the database does it, only ever for the caller.
create function public.delete_my_account() returns void
language sql security definer set search_path = '' as
$$ delete from auth.users where id = (select auth.uid()) $$;

revoke execute on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;
