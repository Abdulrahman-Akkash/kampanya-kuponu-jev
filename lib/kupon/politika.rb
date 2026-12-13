# frozen_string_literal: true

module Kupon
  # Süre ölçen blok (CLOCK_MONOTONIC, ondalıklı ms).
  module Zamanlayici
    module_function

    def olc
      t0 = Process.clock_gettime(Process::CLOCK_MONOTONIC, :float_millisecond)
      sonuc = yield
      [sonuc, Process.clock_gettime(Process::CLOCK_MONOTONIC, :float_millisecond) - t0]
    end
  end

  # ÖNCE: herkese aynı kupon (ya da hiç kupon). Çelişkinin iki ucu.
  class SabitPolitika
    attr_reader :ad

    def initialize(eylem, ad:)
      @eylem = eylem
      @ad = ad
    end

    def karar_ver(_sepet)
      _, ms = Zamanlayici.olc { @eylem }
      Karar.new(eylem: @eylem, neden: :sabit, ms:)
    end
  end

  # SONRA (Jev'siz karşılaştırma): TRIZ #3 Yerel kalite'nin elle yazılmış kural hali.
  # Jev'in neyi ekleyip eklemediğini görmek için ölçüme konur.
  class KuralPolitikasi
    def ad = "Sonra: kural (TRIZ, Jev'siz)"

    def karar_ver(sepet)
      eylem, ms = Zamanlayici.olc { kural(sepet) }
      Karar.new(eylem:, neden: :kural, ms:)
    end

    private

    def kural(s)
      return :kupon_yok if s.ayni_cihazda_hesap > 2 || (s.hesap_yasi_gun < 7 && s.tek_kullanimlik_eposta)
      return :kupon_yok if s.onceki_siparis >= 2 && s.sepette_bekleme_dk < 10 # zaten alacak
      return :kupon_yok if s.sepette_bekleme_dk > 120                         # vitrin gezgini
      return :buyuk_kupon if s.rakip_fiyat_bakti && s.kupon_kodu_denedi
      return :kucuk_kupon if s.odeme_sayfasina_geldi || s.sepette_bekleme_dk >= 10

      :kupon_yok
    end
  end

  # SONRA: Jev her sepet için karar noktasında seçer (TRIZ #3 Yerel kalite + #35 Parametre değişimi
  # + koşulda ayırma). İstemci havuzu: her iş parçacığı kendi kalıcı bağlantısını kullanır.
  class JevPolitikasi
    def ad = "Sonra: Jev (TRIZ + Jev)"

    def initialize(istemciler:, secenekler:, esikler:)
      @havuz = Queue.new
      Array(istemciler).each { @havuz << it }
      @sorular = Sorular.kur(secenekler)
      @min_guven = Float(esikler.fetch(:min_guven))
      @kotuye_esik = Float(esikler.fetch(:kotuye_kullanim))
    end

    def karar_ver(sepet)
      istemci = @havuz.pop
      yanit, ms = Zamanlayici.olc { istemci.sor(sepet.durum_metni, @sorular) }
      Karar.new(**KararAyristirici.ayristir(yanit, min_guven: @min_guven, kotuye_esik: @kotuye_esik), ms:)
    ensure
      @havuz << istemci if istemci
    end
  end

  # data/secenekler.yml -> Jev `questions` gövdesi
  module Sorular
    module_function

    def kur(veri)
      kupon = veri.fetch(:kupon)
      kotuye = veri.fetch(:kotuye_kullanim)
      {
        kupon: { type: "choice", instructions: kupon.fetch(:talimat), criteria: kupon.fetch(:secenekler) },
        kotuye_kullanim: { type: "noul", instructions: kotuye.fetch(:talimat),
                           criteria: { true: kotuye.fetch(:dogru), false: kotuye.fetch(:yanlis) } }
      }
    end
  end
end
