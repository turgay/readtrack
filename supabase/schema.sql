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

-- 3) Serbest okumalar: tarihe bağlı olmayan, sırayla ilerleyen okumalar.
--    pages: start_no..end_no sayfaları. count: 1..end_no kez.
create table public.free_readings (
  id         uuid        primary key default gen_random_uuid(),
  user_id    uuid        not null default auth.uid() references auth.users (id) on delete cascade,
  title      text        not null check (char_length(btrim(title)) between 1 and 80),
  kind       text        not null check (kind in ('pages', 'count')),
  start_no   integer     not null default 1 check (start_no between 1 and 100000),
  end_no     integer     not null check (end_no between 1 and 100000),
  created_at timestamptz not null default now(),
  unique (id, user_id),
  check (end_no >= start_no),
  check (kind = 'pages' or start_no = 1)
);
create index free_readings_user_idx on public.free_readings (user_id);

alter table public.free_readings enable row level security;

create policy "kendi okumalarini gor" on public.free_readings
  for select to authenticated using (user_id = (select auth.uid()));
create policy "kendi okumasini ekle" on public.free_readings
  for insert to authenticated with check (user_id = (select auth.uid()));
create policy "kendi okumasini guncelle" on public.free_readings
  for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "kendi okumasini sil" on public.free_readings
  for delete to authenticated using (user_id = (select auth.uid()));

revoke all on public.free_readings from anon, authenticated;
grant select, delete on public.free_readings to authenticated;
grant insert (title, kind, start_no, end_no) on public.free_readings to authenticated;
grant update (title, start_no, end_no) on public.free_readings to authenticated;

-- 4) Serbest okuma kayıtları: her satır bir ilerleme (from_no..to_no), saat sunucudan.
--    unique (reading_id, from_no): aynı ilerleme iki cihazdan ya da çift dokunuşla iki kez yazılamaz.
create table public.free_entries (
  id         uuid        primary key default gen_random_uuid(),
  user_id    uuid        not null default auth.uid(),
  reading_id uuid        not null,
  from_no    integer     not null check (from_no >= 1),
  to_no      integer     not null,
  logged_at  timestamptz not null default now(),
  check (to_no >= from_no),
  unique (reading_id, from_no),
  foreign key (reading_id, user_id) references public.free_readings (id, user_id) on delete cascade
);
create index free_entries_user_idx on public.free_entries (user_id);
create index free_entries_reading_idx on public.free_entries (reading_id, user_id);

alter table public.free_entries enable row level security;

create policy "kendi kayitlarini gor" on public.free_entries
  for select to authenticated using (user_id = (select auth.uid()));
create policy "kendi kaydini ekle" on public.free_entries
  for insert to authenticated with check (user_id = (select auth.uid()));
create policy "kendi kaydini sil" on public.free_entries
  for delete to authenticated using (user_id = (select auth.uid()));

revoke all on public.free_entries from anon, authenticated;
grant select, delete on public.free_entries to authenticated;
grant insert (reading_id, from_no, to_no) on public.free_entries to authenticated;

-- 5) Haftalık okuma: pazartesi başlar, her hafta per_week sayfa ilerler, wrap_at'ten sonra 1'e döner.
--    Numaralar kesintisizdir: wrap_at = 757 ise 758 numarası 1. sayfadır.
--    week_from haftasının hedefi week_start..week_end; sonraki haftalar bundan hesaplanır.
create table public.weekly_plans (
  id         uuid        primary key default gen_random_uuid(),
  user_id    uuid        not null default auth.uid() references auth.users (id) on delete cascade,
  title      text        not null check (char_length(btrim(title)) between 1 and 80),
  start_no   integer     not null check (start_no >= 1),
  week_from  date        not null check (extract(isodow from week_from) = 1),
  week_start integer     not null,
  week_end   integer     not null,
  per_week   integer     not null check (per_week between 1 and 100),
  wrap_at    integer     not null check (wrap_at between 1 and 10000),
  created_at timestamptz not null default now(),
  unique (id, user_id),
  check (week_start >= start_no and week_end >= week_start)
);
create index weekly_plans_user_idx on public.weekly_plans (user_id);
alter table public.weekly_plans enable row level security;
create policy "kendi haftalik planini gor" on public.weekly_plans
  for select to authenticated using (user_id = (select auth.uid()));
create policy "kendi haftalik planini ekle" on public.weekly_plans
  for insert to authenticated with check (user_id = (select auth.uid()));
create policy "kendi haftalik planini guncelle" on public.weekly_plans
  for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
revoke all on public.weekly_plans from anon, authenticated;
grant select on public.weekly_plans to authenticated;
grant insert (title, start_no, week_from, week_start, week_end, per_week, wrap_at) on public.weekly_plans to authenticated;
grant update (title, week_from, week_start, week_end, per_week, wrap_at) on public.weekly_plans to authenticated;

-- 6) Haftalık okuma kayıtları (free_entries ile aynı yapı).
create table public.weekly_entries (
  id         uuid        primary key default gen_random_uuid(),
  user_id    uuid        not null default auth.uid(),
  reading_id uuid        not null,
  from_no    integer     not null check (from_no >= 1),
  to_no      integer     not null,
  logged_at  timestamptz not null default now(),
  check (to_no >= from_no),
  unique (reading_id, from_no),
  foreign key (reading_id, user_id) references public.weekly_plans (id, user_id) on delete cascade
);
create index weekly_entries_user_idx on public.weekly_entries (user_id);
create index weekly_entries_reading_idx on public.weekly_entries (reading_id, user_id);
alter table public.weekly_entries enable row level security;
create policy "kendi haftalik kaydini gor" on public.weekly_entries
  for select to authenticated using (user_id = (select auth.uid()));
create policy "kendi haftalik kaydini ekle" on public.weekly_entries
  for insert to authenticated with check (user_id = (select auth.uid()));
create policy "kendi haftalik kaydini sil" on public.weekly_entries
  for delete to authenticated using (user_id = (select auth.uid()));
revoke all on public.weekly_entries from anon, authenticated;
grant select, delete on public.weekly_entries to authenticated;
grant insert (reading_id, from_no, to_no) on public.weekly_entries to authenticated;
