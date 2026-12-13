# Kampanya Kuponu: Jev + TRIZ vaka çalışması

**YZM379, Ödev Uzatması (Vaka #18)** · Abdulrahman Akkash · Ruby 3.4 CLI

## Vaka: E-ticaret sitesi, herkese aynı kupon dönüşümü artırır ama kârı eritir ve sömürülür

| | |
|---|---|
| **Kim acı çekiyor?** | Kampanya ekibi ve şirket kasası: kupon, zaten alacak müşteriye de, çoklu hesap açan kupon avcısına da gidiyor. |
| **↑ İyileşen** | Dönüşüm oranı (%): satın alan sepet / tüm sepetler |
| **↓ Bozulan** | Kâr marjı (%): net kâr / ciro, ayrıca net kâr (₺/sepet). Kötüye kullanım (adet): çoklu hesabın kullandığı kupon sayısı |
| **Fiziksel çelişki** | Kupon **olmalı** (kararsız müşteriyi ikna eder) ve **olmamalı** (sadık müşteride indirim boşa gider, avcı sömürür). |
| **TRIZ** | **#3 Yerel kalite**: herkese aynı kupon yerine her sepete kendi koşuluna göre kupon. **#35 Parametre değişimi**: kupon oranı sabit değil, sepet başına %20 / %7 / %0. **Koşulda ayırma**: kötüye kullanım olasılığı ≥ 0,60 ise kupon kilitlenir, güven < 0,45 ise karar insana bırakılır. |
| **Jev karar noktası** | "Bu sepete ödeme öncesi hangi kupon gösterilmeli?" → `[Büyük kupon, Küçük kupon, Kupon yok, Hiçbiri]`. Aynı çağrıda ikinci soru (evet/hayır): "Bu oturum kupon sömüren sahte/çoklu bir hesaba mı ait?" |
| **Hiçbiri** | Jev "Hiçbiri" derse veya güveni eşiğin altındaysa program kupon **uydurmaz**: sepete otomatik kupon gösterilmez, sepet insan kuyruğuna yazılır. |

### Öncesi / sonrası ölçüm (sepet simülasyonu)

"Önce" sütunları çelişkinin iki ucudur: hiç kupon vermemek (marj korunur, dönüşüm düşük) ve mevcut kampanya (herkese büyük kupon: dönüşüm yüksek, marj ve kötüye kullanım kötü). "Sonra" sütunları TRIZ çözümüdür. Tüm politikalar her koşuda **aynı sepetler ve aynı müşteri zarlarıyla** karşılaştırılır.

<!-- OLCUM:BASLA -->
_5 koşu × 200 sepet, ortalama ± std. sapma_

| Ölçüm | Önce: kupon yok | Önce: herkese büyük kupon | Sonra: kural (TRIZ, Jev'siz) |
| --- | ---: | ---: | ---: |
| ↑ Dönüşüm oranı (%) | 35.0 ± 2.3 | 64.0 ± 2.9 | 48.2 ± 2.4 |
| ↓ Kâr marjı (%) | 35.0 ± 0.0 | 18.8 ± 0.0 | 31.5 ± 0.5 |
| Net kâr / sepet (₺) | 142.80 ± 15.51 | 108.11 ± 4.99 | 164.04 ± 15.42 |
| ↓ Kötüye kullanım (kupon, adet) | 0.0 ± 0.0 | 14.8 ± 4.0 | 0.0 ± 0.0 |
| Sadık müşteriye boşa indirim (₺) | 0 ± 0 | 11940 ± 894 | 0 ± 0 |
| İnsana bırakılan (Hiçbiri, adet) | 0.0 ± 0.0 | 0.0 ± 0.0 | 0.0 ± 0.0 |
| Karar süresi ort. (ms) | 0.0001 ± 0.0000 | 0.0001 ± 0.0000 | 0.0002 ± 0.0000 |
| Karar süresi p95 (ms) | 0.0001 ± 0.0000 | 0.0001 ± 0.0000 | 0.0003 ± 0.0000 |
| Jev maliyeti / koşu ($) | 0.00000 ± 0.00000 | 0.00000 ± 0.00000 | 0.00000 ± 0.00000 |
<!-- OLCUM:BITIR -->

### Çalıştırma

```powershell
$env:JEV_API_KEY = "..."      # AIMLAPI anahtarı; koda ve git'e girmez
ruby uygulama.rb              # oyun: sen ve Jev aynı sepete kupon seçersiniz, karar süresi (ms) ekranda
ruby uygulama.rb olc --readme # 5 koşu × 200 sepet, tabloyu bu README'ye yazar
ruby uygulama.rb olc --jevsiz # anahtarsız: yalnızca Jev'siz politikalar
rake test                     # Minitest, ağa çıkmaz
```

### Yapamadıklarım

- **Jev sütunu henüz ölçülmedi.** Kodu yazdığım makinede `JEV_API_KEY` tanımlı değildi. Yukarıdaki tablo Jev'siz politikalarla alındı. Jev ile ölçüm `ruby uygulama.rb olc --readme` komutuyla alınır ve tabloya "Sonra: Jev (TRIZ + Jev)" sütunu eklenir (5 × 200 = 1 000 Jev çağrısı). İstemci gerçek uç noktaya karşı denendi: geçersiz anahtarla `HTTP 401` döndü ve program anlaşılır bir mesaj verdi. Başarılı bir Jev yanıtı henüz görülmedi.
- **Veri gerçek değil, simülasyon.** Müşteri tipleri ve satın alma olasılıkları (`data/kampanya.yml`) benim varsaydığım sayılar. Gerçek bir mağazanın A/B test verisi yok. Sonuçlar mekanizmayı gösterir, gerçek bir kampanyanın getirisini kanıtlamaz.
- **Kural politikası avantajlı.** Elle yazılan kural, simülasyonu yazan kişi tarafından yazıldı: hangi izin hangi tipe ait olduğunu biliyorum. Gerçek hayatta bu bilgi yoktur. Bu yüzden kural sütunu Jev için bir üst sınır gibi okunmalı, adil bir rakip gibi değil.
- **Eşikler ölçülmedi.** Güven eşiği (0,45) ve kötüye kullanım eşiği (0,60) dersteki önerilere yakın seçildi. Jev verisiyle eşik taraması (ör. 0,3 … 0,8) yapmadım.
- **Uzun vadeli etki yok.** Kuponun müşteriyi "kupon beklemeye alıştırması", iade ve tekrar satın alma modelde yok.

---

## Nasıl çalışıyor?

```
SepetUretici (tohumlu)  ──►  Sepet (gözlenen izler + gizli tip + zar)
                                   │  durum_metni (gizli tip GİTMEZ)
                                   ▼
Politika#karar_ver ── JevPolitikasi ─► JevIstemcisi ─► POST api.aimlapi.com/v1/decisions
                  │                         (Net::HTTP + JSON, kalıcı bağlantı, retry)
                  │                    ◄── probabilities {buyuk_kupon, kucuk_kupon, kupon_yok, hicbiri}
                  │                        + noul P(kötüye kullanım)
                  ├─ KararAyristirici (pattern matching, koşulda ayırma, Hiçbiri)
                  ▼
Simulasyon: zar < P(satın alma | gizli tip, uygulanan kupon) ? satış : yok
            → dönüşüm %, marj %, kâr ₺, kötüye kullanım, boşa indirim, karar ms (ort, p95), $ maliyet
```

- **Jev nedir?** TypeSafe'in "System One" karar modeli. Metin üretmez, verilen seçeneklere olasılık döndürür ([belge](https://docs.aimlapi.com/api-references/decision-models/typesafe/jev)). Olasılıklar doğrudan API yanıtındaki `answers.kupon.probabilities` alanından gelir. Kodda `rand` ya da sabit bir olasılık kullanılmaz. Rastgelelik yalnızca simüle edilen müşterileri üretir.
- **Neden aynı zar?** Her sepetin satın alma zarı sabittir. Bu yüzden politikalar arasındaki fark gürültü değil, kararın kendisidir.
- **Paralellik:** Ölçümde 8 iş parçacığı (`Thread` + `Queue`) ve her biri için kalıcı HTTPS bağlantısı kullanılır. Ağ beklerken GVL bırakılır.
- **Oyun (Kampanya Müdürü):** Her turda bir sepet gösterilir. Jev arka planda düşünürken sen 1–4 arası seçersin. Ardından Jev'in dağılımı, karar süresi (ms), senin seçiminin Jev'in kaçıncı tercihi olduğu ve ceza puanı (0/1/2/5) gösterilir. Son olarak gizli müşteri tipi açılır ve senin kararınla Jev'in kararının beklenen kârı karşılaştırılır. Karne ve rozetler: *Jev'in İkizi*, *Kampanya Kaşifi*, *Kupon Dağıtan Noel Baba*, *Jev'i Kârda Yendin*.

### Dosyalar

| Yol | İçerik |
|---|---|
| `uygulama.rb` | CLI (`oyun`, `olc`) |
| `data/secenekler.yml` | Jev sorusu, seçenekler (Hiçbiri dahil) ve kötüye kullanım sorusu |
| `data/kampanya.yml` | İndirim oranları, brüt marj, eşikler, müşteri tipleri |
| `lib/kupon/jev_istemcisi.rb` | Net::HTTP + JSON istemcisi, `ENV.fetch` + `abort`, retry |
| `lib/kupon/karar.rb` | `Karar` (Data), yanıt ayrıştırma, Hiçbiri ve koşulda ayırma |
| `lib/kupon/politika.rb` | Sabit / kural / Jev politikaları, süre ölçümü |
| `lib/kupon/simulasyon.rb` | Sepet simülasyonu ve metrikler |
| `lib/kupon/olcum.rb` | 5+ koşu, ortalama ± std. sapma, Markdown tablo |
| `lib/kupon/oyun.rb` | Oyunlaştırma: tur, ceza, karne, rozet |
| `test/` | Minitest: ayrıştırma, Hiçbiri, istemci (sahte bağlantı), simülasyon, oyun |
| `sonuclar/` | Her ölçüm koşusunun tablosu |

### Kaynaklar

- TypeSafe Jev API belgesi (AIMLAPI): https://docs.aimlapi.com/api-references/decision-models/typesafe/jev
- K. Rea, "TRIZ and Software — 40 Principle Analogies", The TRIZ Journal, 2001
- D. Mann, "TRIZ For Software?", 2004
- Atıf: Jev + TRIZ fikri: YZM379, Dr. Nurettin ŞENYER
