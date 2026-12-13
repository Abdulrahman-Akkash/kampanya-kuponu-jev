# frozen_string_literal: true

require_relative "test_helper"

# Oyunlaştırma: ceza kuralı, girdi döngüsü, karne (sahte Jev, ağ yok).
class OyunTest < Minitest::Test
  include TestYardimcisi

  def oyun(yanit, girdi)
    cikti = StringIO.new
    politika = Kupon::JevPolitikasi.new(istemciler: [SahteJev.new(yanit)], secenekler: Kupon.secenekler,
                                        esikler: kampanya.fetch(:esikler))
    o = Kupon::Oyun.new(politika:, simulasyon: Kupon::Simulasyon.new(kampanya), sepetler: [sepet],
                        girdi: StringIO.new(girdi), cikti:)
    o.oyna
    cikti.string
  end

  def test_ceza_kurali
    assert_equal [0, 1, 2, 5], [0, 0.05, 0.3, 0.65].map { Kupon::Oyun.ceza(it) }
  end

  def test_jevle_ayni_secim_ceza_almaz_ve_rozet_verir
    ekran = oyun(jev_yaniti({ buyuk_kupon: 0.1, kucuk_kupon: 0.8, kupon_yok: 0.05, hicbiri: 0.05 }), "2\n")
    assert_match "Jev'in 1. tercihi) → 0 ceza", ekran
    assert_match "Rozet        : Jev'in İkizi", ekran
    assert_match(/Jev \(\d+\.\d ms\)/, ekran, "Karar süresi ekranda görünmeli")
  end

  def test_gecersiz_girdi_tekrar_sorulur
    ekran = oyun(jev_yaniti({ buyuk_kupon: 0.1, kucuk_kupon: 0.8, kupon_yok: 0.05, hicbiri: 0.05 }), "08x\nabc\n9\n3\n")
    assert_equal 3, ekran.scan("arası bir sayı").size
    assert_match "Senin kararın: Kupon yok", ekran
  end

  def test_jev_hicbiri_derse_oyunda_kupon_uydurmaz
    ekran = oyun(jev_yaniti({ buyuk_kupon: 0.05, kucuk_kupon: 0.05, kupon_yok: 0.1, hicbiri: 0.8 }), "4\n")
    assert_match "Jev kararı : Hiçbiri (insana sor) — Hiçbiri: kupon uydurmuyorum", ekran
  end

  def test_eof_oyunu_karneyle_bitirir
    ekran = oyun(jev_yaniti({ kupon_yok: 1.0 }), "")
    assert_match "Hiç tur oynanmadı.", ekran
  end
end
