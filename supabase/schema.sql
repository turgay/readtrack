-- Günlük okuma takibi: Supabase şeması
-- Supabase > SQL Editor içine yapıştırıp bir kez çalıştır.

-- 1) İşaretler: her satır bir okuma işareti. Satır varsa okundu, yoksa okunmadı.
create table public.reading_ticks (
  user_id    uuid        not null default auth.uid() references auth.users (id) on delete cascade,
  day        date        not null,
  key        text        not null check (key ~ '^[fjp]_[0-9]{1,3}$'),
  checked_at timestamptz not null default now(),
  primary key (user_id, day, key)
);

alter table public.reading_ticks enable row level security;

create policy "kendi isaretlerini gor" on public.reading_ticks
  for select to authenticated using (user_id = (select auth.uid()));
create policy "kendi isaretini ekle" on public.reading_ticks
  for insert to authenticated with check (user_id = (select auth.uid()));
create policy "kendi isaretini sil" on public.reading_ticks
  for delete to authenticated using (user_id = (select auth.uid()));

-- İşaret saati her zaman sunucunun saatidir: istemci yalnızca gün ve anahtarı gönderebilir,
-- user_id ve checked_at varsayılan değerlerden gelir. Güncelleme izni yok, işaret değiştirilemez.
revoke all on public.reading_ticks from anon, authenticated;
grant select, delete on public.reading_ticks to authenticated;
grant insert (day, key) on public.reading_ticks to authenticated;

-- 2) Ayarlar: kullanıcı başına tek satır (sabit sayfalar, cüz sayfası, ilerleyen plan).
create table public.reading_config (
  user_id    uuid        primary key default auth.uid() references auth.users (id) on delete cascade,
  data       jsonb       not null,
  updated_at timestamptz not null default now()
);

alter table public.reading_config enable row level security;

create policy "kendi ayarini gor" on public.reading_config
  for select to authenticated using (user_id = (select auth.uid()));
create policy "kendi ayarini ekle" on public.reading_config
  for insert to authenticated with check (user_id = (select auth.uid()));
create policy "kendi ayarini guncelle" on public.reading_config
  for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

revoke all on public.reading_config from anon, authenticated;
grant select, insert, update on public.reading_config to authenticated;
