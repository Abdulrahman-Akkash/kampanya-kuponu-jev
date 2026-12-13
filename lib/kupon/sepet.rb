# frozen_string_literal: true

module Kupon
  # Bir alışveriş oturumu. `tip` ve `zar` gizlidir: Jev'e gönderilmez,
  # yalnızca simülasyon sonucunu (aldı mı?) belirlemek için kullanılır.
  Sepet = Data.define(
    :no, :tutar, :urun_adedi, :hesap_yasi_gun, :onceki_siparis, :ayni_cihazda_hesap,
    :sepette_bekleme_dk, :rakip_fiyat_bakti, :kupon_kodu_denedi, :odeme_sayfasina_geldi,
    :tek_kullanimlik_eposta, :tip, :zar
  ) do
    def evet_hayir(deger) = deger ? "evet" : "hayır"

    # Jev'e giden `state`: yalnızca gözlenebilen izler.
    def durum_metni
      <<~DURUM
        Sepet tutarı: #{format("%.2f", tutar)} TL (#{urun_adedi} ürün)
        Hesap yaşı: #{hesap_yasi_gun} gün, önceki sipariş sayısı: #{onceki_siparis}
        Aynı cihazdan açılmış hesap sayısı: #{ayni_cihazda_hesap}
        Ürünler sepette bekleme süresi: #{sepette_bekleme_dk} dakika
        Başka sekmede rakip sitede aynı ürünün fiyatına baktı: #{evet_hayir(rakip_fiyat_bakti)}
        Kupon alanına kod yazmayı denedi: #{evet_hayir(kupon_kodu_denedi)}
        Daha önce ödeme sayfasına gelip geri döndü: #{evet_hayir(odeme_sayfasina_geldi)}
        Tek kullanımlık (geçici) e-posta adresi: #{evet_hayir(tek_kullanimlik_eposta)}
      DURUM
    end
  end

  # Tohumlu sepet üretici. Aynı tohum = aynı sepetler (tekrarlanabilir koşu).
  # Rastgelelik yalnızca DÜNYAYI üretir; karar olasılıkları buradan gelmez.
  class SepetUretici
    def initialize(tipler, tohum:)
      @tipler = tipler
      @rng = Random.new(tohum)
    end

    def uret(adet) = (1..adet).map { sepet(it) }

    private

    def sepet(no)
      tip = tip_sec
      Sepet.new(no:, tip:, zar: @rng.rand, tutar: tutar, urun_adedi: aralik(1, 6),
                **izler(tip))
    end

    def tip_sec
      r = @rng.rand
      toplam = 0.0
      @tipler.each { |ad, t| return ad if r < (toplam += t.fetch(:pay)) }
      @tipler.keys.last
    end

    def tutar = (150 + (@rng.rand**2) * 2850).round(2)
    def aralik(alt, ust) = @rng.rand(alt..ust)
    def olasilikla(p) = @rng.rand < p

    # Her tipin iz profili. Kasıtlı olarak örtüşen aralıklar: karar kolay değildir.
    def izler(tip)
      case tip
      in :kararli
        { hesap_yasi_gun: aralik(120, 2000), onceki_siparis: aralik(2, 30), ayni_cihazda_hesap: cihaz(0.05),
          sepette_bekleme_dk: aralik(1, 8), rakip_fiyat_bakti: olasilikla(0.10), kupon_kodu_denedi: olasilikla(0.10),
          odeme_sayfasina_geldi: olasilikla(0.15), tek_kullanimlik_eposta: olasilikla(0.01) }
      in :kararsiz
        { hesap_yasi_gun: aralik(20, 1500), onceki_siparis: aralik(0, 6), ayni_cihazda_hesap: cihaz(0.05),
          sepette_bekleme_dk: aralik(8, 90), rakip_fiyat_bakti: olasilikla(0.30), kupon_kodu_denedi: olasilikla(0.25),
          odeme_sayfasina_geldi: olasilikla(0.70), tek_kullanimlik_eposta: olasilikla(0.02) }
      in :fiyat_hassas
        { hesap_yasi_gun: aralik(20, 1500), onceki_siparis: aralik(0, 5), ayni_cihazda_hesap: cihaz(0.05),
          sepette_bekleme_dk: aralik(5, 60), rakip_fiyat_bakti: olasilikla(0.80), kupon_kodu_denedi: olasilikla(0.55),
          odeme_sayfasina_geldi: olasilikla(0.45), tek_kullanimlik_eposta: olasilikla(0.03) }
      in :gezgin
        { hesap_yasi_gun: aralik(0, 1500), onceki_siparis: aralik(0, 2), ayni_cihazda_hesap: cihaz(0.05),
          sepette_bekleme_dk: aralik(60, 900), rakip_fiyat_bakti: olasilikla(0.20), kupon_kodu_denedi: olasilikla(0.05),
          odeme_sayfasina_geldi: olasilikla(0.05), tek_kullanimlik_eposta: olasilikla(0.03) }
      in :kupon_avcisi
        { hesap_yasi_gun: aralik(0, 3), onceki_siparis: 0, ayni_cihazda_hesap: aralik(2, 7),
          sepette_bekleme_dk: aralik(1, 6), rakip_fiyat_bakti: olasilikla(0.15), kupon_kodu_denedi: olasilikla(0.90),
          odeme_sayfasina_geldi: olasilikla(0.30), tek_kullanimlik_eposta: olasilikla(0.65) }
      end
    end

    def cihaz(paylasim_olasiligi) = olasilikla(paylasim_olasiligi) ? 2 : 1
  end
end
