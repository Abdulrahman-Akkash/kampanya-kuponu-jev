# frozen_string_literal: true

module Kupon
  # Bir koşunun ölçülen sonuçları.
  Sonuc = Data.define(
    :politika, :sepet, :satis, :ciro, :kar, :kotuye_kullanim, :bosa_indirim,
    :insana, :karar_ms, :karar_p95_ms, :toplam_ms, :maliyet_usd, :dagilim
  ) do
    def donusum = satis.fdiv(sepet)                     # ↑ iyileşen
    def marj = ciro.zero? ? 0.0 : kar.fdiv(ciro)          # ↓ bozulan (1)
    def kar_sepet_basi = kar.fdiv(sepet)
  end

  # Sepet simülasyonu: dönüşüm × maliyet.
  # Her sepetin zarı sabittir (ortak rastgele sayılar): politikalar AYNI müşterilerle karşılaştırılır.
  class Simulasyon
    SIRA = { kupon_yok: 0, kucuk_kupon: 1, buyuk_kupon: 2 }.freeze

    def initialize(kampanya, is_parcacigi: 8)
      @ekonomi = kampanya.fetch(:ekonomi)
      @tipler = kampanya.fetch(:tipler)
      @is_parcacigi = is_parcacigi
    end

    def kos(sepetler, politika, ilerleme: nil)
      kararlar, toplam_ms = Zamanlayici.olc { karar_topla(sepetler, politika, ilerleme) }
      degerlendir(politika.ad, sepetler, kararlar, toplam_ms)
    end

    # Tek sepet için gerçek sonuç: aldı mı, kâr, indirim.
    def sonuc(sepet, eylem)
      p = @tipler.fetch(sepet.tip).fetch(:satin_alma).fetch(SIRA.fetch(eylem))
      return { aldi: false, ciro: 0.0, kar: 0.0, indirim: 0.0 } unless sepet.zar < p

      oran = @ekonomi.fetch(:indirim).fetch(eylem)
      indirim = sepet.tutar * oran
      { aldi: true, ciro: sepet.tutar - indirim, kar: sepet.tutar * @ekonomi.fetch(:brut_marj) - indirim, indirim: }
    end

    # Bir kupon kararının beklenen kârı (oyun karnesi için; gizli tipi bilen "hakem").
    def beklenen_kar(sepet, eylem)
      p = @tipler.fetch(sepet.tip).fetch(:satin_alma).fetch(SIRA.fetch(eylem))
      p * sepet.tutar * (@ekonomi.fetch(:brut_marj) - @ekonomi.fetch(:indirim).fetch(eylem))
    end

    private

    # Thread + Queue: karar çağrıları paralel (ağ G/Ç'si beklerken GVL bırakılır).
    def karar_topla(sepetler, politika, ilerleme)
      kuyruk = Queue.new
      sepetler.each_with_index { |s, i| kuyruk << [s, i] }
      kuyruk.close
      kararlar = Array.new(sepetler.size)
      kilit = Mutex.new
      biten = 0
      isciler = Array.new([@is_parcacigi, sepetler.size].min) do
        Thread.new do
          while (is = kuyruk.pop)
            sepet, i = is
            kararlar[i] = politika.karar_ver(sepet)
            kilit.synchronize { ilerleme&.call(biten += 1, sepetler.size) }
          end
        end
      end
      isciler.each(&:join)
      kararlar
    end

    def degerlendir(ad, sepetler, kararlar, toplam_ms)
      sonuclar = sepetler.zip(kararlar).map { |s, k| [s, k, sonuc(s, k.uygulanan)] }
      satilan = sonuclar.select { it[2][:aldi] }
      sureler = kararlar.map(&:ms).sort
      Sonuc.new(
        politika: ad, sepet: sepetler.size, satis: satilan.size,
        ciro: satilan.sum { it[2][:ciro] }, kar: satilan.sum { it[2][:kar] },
        kotuye_kullanim: satilan.count { |s, k, _| s.tip == :kupon_avcisi && k.uygulanan != :kupon_yok },
        bosa_indirim: satilan.select { |s, _, _| s.tip == :kararli }.sum { it[2][:indirim] },
        insana: kararlar.count(&:insana_mi?),
        karar_ms: sureler.sum / sureler.size, karar_p95_ms: sureler[(sureler.size * 0.95).ceil - 1],
        toplam_ms:, maliyet_usd: kararlar.sum(&:maliyet_usd),
        dagilim: kararlar.map(&:eylem).tally
      )
    end
  end
end
