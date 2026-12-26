# readtrack

Günlük Kur'an okuma takibi. Tek sayfalık statik uygulama; kayıtlar Supabase'de
tutulur, giriş Google hesabıyla yapılır.

## Yapı

| Yol | Ne |
|---|---|
| `public/index.html` | Uygulamanın tamamı (HTML, CSS, JS tek dosyada) |
| `supabase/schema.sql` | Tablolar ve satır bazlı erişim kuralları |
| `netlify.toml` | Netlify ayarı: `public/` yayınlanır, derleme adımı yoktur |

## Okuma kuralları

- **Sabit sayfalar:** Belirlenen tarihe kadar her gün aynı sayfalar.
- **Cüz sayfası:** Ayın günü cüz numarasıdır; her cüz 20 sayfa sayılır, cüzün N. sayfası
  okunur (N = 12 için 12, 32, 52…). Ayın 31'inde cüz okuması yoktur.
- **Sıradaki sayfalar:** Günde iki sayfa ilerler, 604'ten sonra 1'e döner, başladığı
  sayfaya gelince biter.
- Plan her gün tarihe göre ilerler; okunmayan günler "Okunmayı bekleyenler" listesinde kalır.

- **Haftalık okuma:** Pazartesi başlar, pazar biter. Hedef her hafta belirlenen sayfa kadar ilerler,
  kitabın son sayfasından sonra 1'e döner. Kalan sayfalar sonraki hafta ayrıca gösterilir,
  fazla okunan sayfalar gelecek haftaya sayılır.
- **Serbest okumalar:** Tarihe bağlı değildir, bekleyenlere girmez. Sayfa aralığında son okunan
  sayfa, tekrar sayısında okunan adet kaydedilir; son kayıt geri alınabilir.

Değerlerin hepsi uygulamadaki Ayarlar bölümünden değişir.

## Supabase

Proje: **QuranRead** (`abrpasmtozhehqdhsnoe`). `supabase/schema.sql` projeye uygulanmıştır.

- `reading_ticks`: her satır bir işaret (`day`, `key`, `checked_at`). İşaret saati
  sunucudan gelir; istemci saati gönderemez, işareti güncelleyemez.
- `reading_config`: kullanıcı başına tek satır ayar.
- `weekly_plans`: haftalık okuma planı; en son eklenen satır geçerlidir. Numaralar kesintisizdir
  (`wrap_at` = 757 ise 758 numarası 1. sayfadır).
- `weekly_entries`: haftalık okuma kayıtları, `free_entries` ile aynı yapıda.
- `free_readings`: serbest okumalar (`pages` sayfa aralığı ya da `count` tekrar sayısı).
- `free_entries`: serbest okuma kayıtları (`from_no`–`to_no`, `logged_at` sunucudan).
  Aynı ilerleme iki kez yazılamaz (`unique (reading_id, from_no)`).

`index.html` içindeki anahtar publishable anahtardır, depoda durması sorun değildir.
`secret` / `service_role` anahtarı bu depoya asla girmemelidir.

## Yayın (Netlify)

1. Netlify'da depoyu bağla. Build command boş, publish directory `public`
   (`netlify.toml` bunu zaten söyler).
2. Google Cloud > APIs & Services > Credentials > OAuth client ID (Web application):
   - Authorized JavaScript origins: Netlify adresi
   - Authorized redirect URIs: `https://abrpasmtozhehqdhsnoe.supabase.co/auth/v1/callback`
3. Supabase > Authentication > Sign In / Providers > Google: Client ID ve Client Secret'ı gir, sağlayıcıyı aç.
4. Supabase > Authentication > URL Configuration: Site URL olarak Netlify adresini yaz,
   Redirect URLs listesine adresi sonuna `/**` ekleyerek gir.

Yalnızca kendi hesabın girebilsin istersen Google Cloud'da onay ekranını **Testing**
durumunda bırak ve test kullanıcısı olarak yalnızca kendi adresini ekle.

## Yerelde çalıştırma

```sh
npx serve public
```

Yerelde Google girişi için `http://localhost:3000` adresini Supabase Redirect URLs
listesine ve Google'daki JavaScript origins listesine eklemek gerekir.
