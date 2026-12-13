# AGENTS.md: Kampanya Kuponu (YZM379 Vaka #18)

Bu repo tek bir problemin aracıdır: e-ticaret kampanya kuponunda **dönüşüm ↑ ↔ kâr marjı / kötüye kullanım ↓** çelişkisi.
Jev (TypeSafe System One) her sepet için kupon seçer. Simülasyon öncesini ve sonrasını ölçer.

## Komutlar

- Test: `rake test` (ağa çıkmaz, sahte model ve sahte bağlantı kullanır)
- Ölçüm: `ruby uygulama.rb olc [--jevsiz] [--readme] [--kosu 5] [--sepet 200]`
- Oyun: `ruby uygulama.rb [oyun] [--tur 5]` (JEV_API_KEY gerekir)

## Değişmezler (bozma)

- Jev olasılıkları yalnızca API yanıtından (`answers.kupon.probabilities`) gelir. Karar için `rand`, sabit sayı ya da "yüzde ver" istemi YASAK. `Random` yalnızca simüle edilen müşteriyi üretir.
- Seçenekler `data/secenekler.yml` içinde durur ve `hicbiri` her zaman bulunur. `hicbiri`, düşük güven veya tanımsız seçenek gelirse `Karar#eylem == :hicbiri` olur ve otomatik kupon gösterilmez (`uygulanan == :kupon_yok`).
- Sepetin gizli alanları (`tip`, `zar`) asla `durum_metni` ile Jev'e gönderilmez.
- Politikalar her koşuda aynı sepetler üzerinde karşılaştırılır (ortak zar). Ölçüm en az 5 koşudur.
- API anahtarı yalnızca `ENV.fetch("JEV_API_KEY")` ile okunur. Koda, README'ye, `sonuclar/` dosyalarına veya git geçmişine yazılmaz.

## Ruby kuralları (YZM379 cookbook)

- Kullanıcı girdisi `Integer(s, 10, exception: false)` ile okunur. `to_i` YASAK.
- İlk eşleşme için `detect`, seçip dönüştürmek için `filter_map` kullanılır. Sıralama `sort_by` / `max_by` ile yapılır.
- Değer nesnesi `Data.define` ile tanımlanır. `OpenStruct` YASAK.
- YAML `safe_load_file(..., symbolize_names: true)` ile yüklenir. `YAML.load` YASAK.
- Süre ölçümü `CLOCK_MONOTONIC` ile yapılır. `Time.now` farkı YASAK.
- Ağ hatasında `retry` kullanılır ve anlamlı bir `raise` yapılır (`AgHatasi`, `cause` korunur).
- Ağa çıkan her sınıf bağımlılığını `initialize` içinde parametre olarak alır (`baglanti_fabrikasi:`, `istemciler:`).
- Monkey patch ve `method_missing` YASAK. Test için alt sınıf veya ördek tipleme kullanılır.
- Her dosya `# frozen_string_literal: true` ile başlar. Testler `-w` ile uyarısız geçmelidir.
