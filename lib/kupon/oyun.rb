# frozen_string_literal: true

module Kupon
  # Oyunlaştırma: "Kampanya Müdürü". Sen ve Jev aynı sepete kupon seçersiniz.
  # Jev arka planda (Thread) düşünürken sen de düşünürsün; karar süresi (ms) ekranda.
  # Tur sonunda gizli müşteri tipi açılır ve iki kararın beklenen kârı karşılaştırılır.
  class Oyun
    ETIKET = { buyuk_kupon: "Büyük kupon (%20)", kucuk_kupon: "Küçük kupon (%7)",
               kupon_yok: "Kupon yok", hicbiri: "Hiçbiri (insana sor)" }.freeze
    NEDEN = { model: "", hicbiri: " — Hiçbiri: kupon uydurmuyorum, sepet insana", dusuk_guven:
              " — güven eşiğin altında: kupon uydurmuyorum, sepet insana",
              kotuye_kullanim: " — kötüye kullanım şüphesi: kupon engellendi" }.freeze

    def initialize(politika:, simulasyon:, sepetler:, girdi: $stdin, cikti: $stdout)
      @politika = politika
      @simulasyon = simulasyon
      @sepetler = sepetler
      @girdi = girdi
      @cikti = cikti
      @karne = []
    end

    def oyna
      @cikti.puts "\n=== KAMPANYA MÜDÜRÜ: #{@sepetler.size} tur ===\n"
      @sepetler.each.with_index(1) do |sepet, tur_no|
        tur(sepet, tur_no) or break
      end
      karne
    end

    def tur(sepet, tur_no)
      is_parcacigi = Thread.new { @politika.karar_ver(sepet) }   # 1) Jev hemen başlar
      is_parcacigi.report_on_exception = false
      @cikti.puts "\n--- Tur #{tur_no}: Sepet ##{sepet.no} ---"
      @cikti.puts sepet.durum_metni
      secim = sec(ETIKET.keys) or return false                    # 2) sen düşünürsün
      karar = is_parcacigi.value                                  # 3) Jev'in kararı
      kaydet(sepet, secim, karar)
      true
    rescue JevHatasi => e
      @cikti.puts "Jev hatası: #{e.message}"
      false
    end

    def sec(adaylar)
      adaylar.each.with_index(1) { |a, i| @cikti.puts "  #{i}) #{ETIKET.fetch(a)}" }
      loop do
        @cikti.print "Kararın > "
        satir = @girdi.gets or return nil
        no = Integer(satir.strip, 10, exception: false)
        return adaylar[no - 1] if no&.between?(1, adaylar.size)

        @cikti.puts "1-#{adaylar.size} arası bir sayı girin."
      end
    end

    def self.ceza(fark)
      case fark
      when 0 then 0
      when 0...0.10 then 1
      when 0.10...0.50 then 2
      else 5
      end
    end

    def karne
      return @cikti.puts("Hiç tur oynanmadı.") if @karne.empty?

      sen = @karne.sum { it[:sen_kar] }
      jev = @karne.sum { it[:jev_kar] }
      en_iyi = @karne.sum { it[:en_iyi_kar] }
      ceza = @karne.sum { it[:ceza] }
      @cikti.puts <<~KARNE

        ================ KARNE ================
        #{@karne.map { format("Tur %d  sen: %-18s Jev: %-18s ceza %d  (%7.1f ms)", it[:tur], ETIKET[it[:secim]], ETIKET[it[:jev]], it[:ceza], it[:ms]) }.join("\n")}
        ---------------------------------------
        Beklenen kâr  sen: #{format("%8.2f", sen)} ₺   Jev: #{format("%8.2f", jev)} ₺   en iyi: #{format("%8.2f", en_iyi)} ₺
        Toplam ceza  : #{ceza}   Ort. Jev karar süresi: #{format("%.1f", @karne.sum { it[:ms] } / @karne.size)} ms
        Rozet        : #{rozet(ceza, sen, jev)}
      KARNE
    end

    def rozet(ceza, sen, jev)
      ana = if ceza.zero? then "Jev'in İkizi"
            elsif ceza < 5 then "Kampanya Kaşifi"
            else "Kupon Dağıtan Noel Baba"
            end
      sen > jev ? "#{ana} + Jev'i Kârda Yendin" : ana
    end

    private

    def kaydet(sepet, secim, karar)
      dagilim = karar.dagilim
      fark = dagilim.empty? ? 0 : (dagilim.values.max - dagilim.fetch(secim, 0.0)).round(2)
      sira = dagilim.sort_by { -it.last }.map(&:first).each.with_index(1).to_h
      ceza = Oyun.ceza(fark)
      sen_kar = beklenen(sepet, secim)
      jev_kar = beklenen(sepet, karar.uygulanan)
      en_iyi = SECENEKLER.map { beklenen(sepet, it) }.max
      @cikti.puts <<~SONUC

        Jev (#{format("%.1f", karar.ms)} ms): #{dagilim.sort_by { -it.last }.map { |k, p| format("%%%d %s", (p * 100).round, ETIKET.fetch(k, k)) }.join(" | ")}
        Jev kararı : #{ETIKET.fetch(karar.eylem)}#{NEDEN.fetch(karar.neden, "")}#{karar.kotuye_p ? format("  [P(kötüye kullanım)=%.2f]", karar.kotuye_p) : ""}
        Senin kararın: #{ETIKET.fetch(secim)} (Jev'in #{sira.fetch(secim, "-")}. tercihi) → #{ceza} ceza puanı
        Gizli tip  : #{sepet.tip}  |  beklenen kâr  sen: #{format("%.2f", sen_kar)} ₺  Jev: #{format("%.2f", jev_kar)} ₺  en iyi: #{format("%.2f", en_iyi)} ₺
      SONUC
      @karne << { tur: @karne.size + 1, secim:, jev: karar.eylem, ceza:, ms: karar.ms,
                  sen_kar:, jev_kar:, en_iyi_kar: en_iyi }
    end

    # "Hiçbiri" seçen oyuncu da kupon göstermemiş sayılır (insan kuyruğu).
    def beklenen(sepet, eylem) = @simulasyon.beklenen_kar(sepet, eylem == :hicbiri ? :kupon_yok : eylem)
  end
end
