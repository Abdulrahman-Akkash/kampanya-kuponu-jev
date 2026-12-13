# frozen_string_literal: true

module Kupon
  SECENEKLER = %i[buyuk_kupon kucuk_kupon kupon_yok].freeze

  # Bir sepet için verilen karar.
  #   eylem   : :buyuk_kupon | :kucuk_kupon | :kupon_yok | :hicbiri
  #   dagilim : Jev'in seçenek olasılıkları (kural politikasında boş)
  #   neden   : :model | :hicbiri | :dusuk_guven | :kotuye_kullanim | :kural | :sabit
  #   ms      : karar süresi (milisaniye, CLOCK_MONOTONIC)
  Karar = Data.define(:eylem, :dagilim, :guven, :kotuye_p, :neden, :ms, :maliyet_usd) do
    def initialize(eylem:, dagilim: {}, guven: nil, kotuye_p: nil, neden: :model, ms: 0.0, maliyet_usd: 0.0)
      super
    end

    # "Hiçbiri" ya da güvensiz karar: program kupon UYDURMAZ, sepet insan kuyruğuna gider.
    def insana_mi? = eylem == :hicbiri

    # Simülasyonda uygulanan kupon (insana giden sepete otomatik kupon gösterilmez).
    def uygulanan = insana_mi? ? :kupon_yok : eylem
  end

  # Jev yanıtını kendi şemamıza çevirir ve koşulda ayırmayı uygular.
  # Yanıt şekli beklenmedikse NoMatchingPatternError ile gürültülü düşer (fail-closed).
  module KararAyristirici
    module_function

    def ayristir(yanit, min_guven:, kotuye_esik:)
      case yanit
      in { answers: { kupon: { probabilities: Hash => olas } } } unless olas.empty?
        dagilim = olas.to_h { |k, v| [k.to_sym, Float(v)] }
        kotuye_p = kotuye_olasiligi(yanit)
        ilk, p_ilk = dagilim.max_by(&:last)
        eylem, neden = secim(ilk, p_ilk, kotuye_p, min_guven:, kotuye_esik:)
        { eylem:, neden:, dagilim:, guven: p_ilk, kotuye_p:, maliyet_usd: maliyet(yanit) }
      in { error: { message: String => mesaj } }
        raise JevHatasi, "Jev hata döndürdü: #{mesaj}"
      in { message: String => mesaj }
        raise JevHatasi, "Jev hata döndürdü: #{mesaj}"
      end
    end

    # Koşulda ayırma (emniyet kemeri yalnızca ani frende kilitlenir):
    #  1) Kötüye kullanım olasılığı yüksekse kupon hiç gösterilmez.
    #  2) Model "Hiçbiri" diyorsa cevap uydurulmaz.
    #  3) En iyi seçeneğin olasılığı eşiğin altındaysa yine uydurulmaz.
    def secim(ilk, p_ilk, kotuye_p, min_guven:, kotuye_esik:)
      return %i[kupon_yok kotuye_kullanim] if kotuye_p && kotuye_p >= kotuye_esik
      return %i[hicbiri hicbiri] if ilk == :hicbiri
      return %i[hicbiri dusuk_guven] if p_ilk < min_guven
      return %i[hicbiri hicbiri] unless SECENEKLER.include?(ilk)

      [ilk, :model]
    end

    def kotuye_olasiligi(yanit)
      case yanit
      in { answers: { kotuye_kullanim: { noul: Numeric => p } } } then Float(p)
      else nil
      end
    end

    def maliyet(yanit)
      case yanit
      in { meta: { usage: { usd_spent: Numeric => usd } } } then Float(usd)
      else 0.0
      end
    end
  end
end
