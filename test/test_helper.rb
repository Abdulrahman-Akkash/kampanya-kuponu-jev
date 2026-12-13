# frozen_string_literal: true

require "minitest/autorun"
require "stringio"
require_relative "../lib/kupon"

module TestYardimcisi
  # Jev'in belgedeki yanıt şekli (https://docs.aimlapi.com/.../typesafe/jev) ile aynı.
  def jev_yaniti(olasiliklar, kotuye: 0.05, usd: 2.25e-05)
    {
      model: "jev-1.14.0",
      answers: {
        kupon: { type: "choice", choice: olasiliklar.max_by(&:last).first.to_s, confidence: 0.9,
                 probabilities: olasiliklar },
        kotuye_kullanim: { type: "noul", noul: kotuye }
      },
      usage: { input_tokens: 400, output_tokens: 70 },
      meta: { usage: { usd_spent: usd }, metrics: { duration_ms: 96 } }
    }
  end

  def sepet(tip: :kararsiz, zar: 0.5, tutar: 1000.0, **izler)
    varsayilan = { no: 1, urun_adedi: 2, hesap_yasi_gun: 300, onceki_siparis: 1, ayni_cihazda_hesap: 1,
                   sepette_bekleme_dk: 30, rakip_fiyat_bakti: false, kupon_kodu_denedi: false,
                   odeme_sayfasina_geldi: true, tek_kullanimlik_eposta: false }
    Kupon::Sepet.new(**varsayilan.merge(izler), tip:, zar:, tutar:)
  end

  def kampanya = Kupon.kampanya
end

# JevIstemcisi ile aynı "ördek": #sor(durum, sorular). Ağa çıkmaz.
class SahteJev
  attr_reader :cagrilar

  def initialize(yanit) = (@yanit = yanit; @cagrilar = [])

  def sor(durum, sorular)
    @cagrilar << [durum, sorular]
    @yanit.respond_to?(:call) ? @yanit.call(durum) : @yanit
  end
end
