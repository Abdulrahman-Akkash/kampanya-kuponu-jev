# frozen_string_literal: true

module Kupon
  # En az 5 koşu: her koşu farklı tohumla yeni sepetler üretir, tüm politikalar
  # o koşunun AYNI sepetleri üzerinde çalışır.
  class Olcum
    Satir = Data.define(:ad, :sonuclar) do
      def ort(&) = sonuclar.sum(&).fdiv(sonuclar.size)

      def sapma(&)
        o = ort(&)
        Math.sqrt(sonuclar.sum { (yield(it) - o)**2 }.fdiv(sonuclar.size))
      end
    end

    def initialize(kampanya, politikalar:, kosu: 5, sepet: 200, tohum: 20261214, cikti: $stdout, is_parcacigi: 8)
      @kampanya = kampanya
      @politikalar = politikalar
      @kosu = kosu
      @sepet = sepet
      @tohum = tohum
      @cikti = cikti
      @simulasyon = Simulasyon.new(kampanya, is_parcacigi:)
    end

    def calistir
      tablo = @politikalar.to_h { [it.ad, []] }
      (1..@kosu).each do |k|
        sepetler = SepetUretici.new(@kampanya.fetch(:tipler), tohum: @tohum + k).uret(@sepet)
        @politikalar.each do |pol|
          sonuc = @simulasyon.kos(sepetler, pol, ilerleme: ilerleme(k, pol))
          tablo[pol.ad] << sonuc
          @cikti.print "\r#{format("koşu %d/%d  %-32s dönüşüm %5.1f%%  marj %5.1f%%  kötüye %3d  karar %8.3f ms",
                                   k, @kosu, pol.ad, sonuc.donusum * 100, sonuc.marj * 100,
                                   sonuc.kotuye_kullanim, sonuc.karar_ms)}\n"
        end
      end
      tablo.map { |ad, sonuclar| Satir.new(ad:, sonuclar:) }
    end

    def self.markdown(satirlar, kosu:, sepet:)
      basliklar = satirlar.map(&:ad)
      metrikler = [
        ["↑ Dönüşüm oranı (%)", ->(s) { s.donusum * 100 }, "%.1f"],
        ["↓ Kâr marjı (%)", ->(s) { s.marj * 100 }, "%.1f"],
        ["Net kâr / sepet (₺)", ->(s) { s.kar_sepet_basi }, "%.2f"],
        ["↓ Kötüye kullanım (kupon, adet)", ->(s) { s.kotuye_kullanim }, "%.1f"],
        ["Sadık müşteriye boşa indirim (₺)", ->(s) { s.bosa_indirim }, "%.0f"],
        ["İnsana bırakılan (Hiçbiri, adet)", ->(s) { s.insana }, "%.1f"],
        ["Karar süresi ort. (ms)", ->(s) { s.karar_ms }, "%.4f"],
        ["Karar süresi p95 (ms)", ->(s) { s.karar_p95_ms }, "%.4f"],
        ["Jev maliyeti / koşu ($)", ->(s) { s.maliyet_usd }, "%.5f"]
      ]
      satir = ->(h) { "| #{h.join(" | ")} |" }
      [
        "_#{kosu} koşu × #{sepet} sepet, ortalama ± std. sapma_",
        "",
        satir.(["Ölçüm", *basliklar]),
        satir.(["---", *basliklar.map { "---:" }]),
        *metrikler.map do |ad, f, bicim|
          satir.([ad, *satirlar.map { |s| "#{format(bicim, s.ort(&f))} ± #{format(bicim, s.sapma(&f))}" }])
        end
      ].join("\n")
    end

    private

    def ilerleme(kosu, pol)
      return nil unless pol.is_a?(JevPolitikasi)

      ->(biten, toplam) { @cikti.print "\rkoşu #{kosu}/#{@kosu}  Jev kararları: #{biten}/#{toplam}   " }
    end
  end
end
