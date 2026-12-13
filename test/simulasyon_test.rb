# frozen_string_literal: true

require_relative "test_helper"

# Çözüm mantığı: ekonomi, ortak zar, Hiçbiri'nin simülasyondaki etkisi (ağa çıkmadan).
class SimulasyonTest < Minitest::Test
  include TestYardimcisi

  def setup = @sim = Kupon::Simulasyon.new(kampanya, is_parcacigi: 2)

  def test_kuponlu_satista_kar_indirim_kadar_duser
    # kararsiz + büyük kupon: P(al)=0.68 > zar 0.5 → satış. Kâr = 1000*0.35 - 1000*0.20
    s = @sim.sonuc(sepet(tip: :kararsiz, zar: 0.5), :buyuk_kupon)
    assert s[:aldi]
    assert_in_delta 800.0, s[:ciro]
    assert_in_delta 150.0, s[:kar]
  end

  def test_kupon_kararsizi_ikna_eder_kuponsuz_almaz
    s = sepet(tip: :kararsiz, zar: 0.5)
    refute @sim.sonuc(s, :kupon_yok)[:aldi]     # 0.30 < 0.5
    assert @sim.sonuc(s, :kucuk_kupon)[:aldi]   # 0.62 > 0.5
  end

  def test_ayni_tohum_ayni_sepetler
    a = Kupon::SepetUretici.new(kampanya.fetch(:tipler), tohum: 7).uret(20)
    b = Kupon::SepetUretici.new(kampanya.fetch(:tipler), tohum: 7).uret(20)
    assert_equal a, b
  end

  def test_hicbiri_diyen_modelde_kupon_verilmez_ve_insana_sayilir
    sahte = SahteJev.new(jev_yaniti({ buyuk_kupon: 0.05, kucuk_kupon: 0.05, kupon_yok: 0.1, hicbiri: 0.8 }))
    politika = Kupon::JevPolitikasi.new(istemciler: [sahte], secenekler: Kupon.secenekler,
                                        esikler: kampanya.fetch(:esikler))
    sepetler = Kupon::SepetUretici.new(kampanya.fetch(:tipler), tohum: 1).uret(30)
    sonuc = @sim.kos(sepetler, politika)
    kuponsuz = @sim.kos(sepetler, Kupon::SabitPolitika.new(:kupon_yok, ad: "yok"))

    assert_equal 30, sonuc.insana
    assert_equal({ hicbiri: 30 }, sonuc.dagilim)
    assert_equal kuponsuz.satis, sonuc.satis, "Hiçbiri → kupon uydurulmaz, kuponsuz ile aynı sonuç"
    assert_equal 0, sonuc.kotuye_kullanim
    assert_in_delta 30 * 2.25e-05, sonuc.maliyet_usd
  end

  def test_celiski_olculur_herkese_kupon_donusumu_artirir_marji_dusurur
    sepetler = Kupon::SepetUretici.new(kampanya.fetch(:tipler), tohum: 42).uret(300)
    yok = @sim.kos(sepetler, Kupon::SabitPolitika.new(:kupon_yok, ad: "yok"))
    herkes = @sim.kos(sepetler, Kupon::SabitPolitika.new(:buyuk_kupon, ad: "herkes"))
    assert_operator herkes.donusum, :>, yok.donusum
    assert_operator herkes.marj, :<, yok.marj
    assert_operator herkes.kotuye_kullanim, :>, 0
  end

  def test_kural_politikasi_coklu_hesaba_kupon_vermez
    avci = sepet(tip: :kupon_avcisi, hesap_yasi_gun: 0, onceki_siparis: 0, ayni_cihazda_hesap: 4,
                 kupon_kodu_denedi: true, rakip_fiyat_bakti: true, tek_kullanimlik_eposta: true)
    assert_equal :kupon_yok, Kupon::KuralPolitikasi.new.karar_ver(avci).eylem
  end

  def test_olcum_tablosu_bes_kosu_ortalama_uretir
    satirlar = Kupon::Olcum.new(kampanya, politikalar: [Kupon::SabitPolitika.new(:kupon_yok, ad: "yok")],
                                          kosu: 5, sepet: 20, cikti: StringIO.new).calistir
    assert_equal 5, satirlar.first.sonuclar.size
    tablo = Kupon::Olcum.markdown(satirlar, kosu: 5, sepet: 20)
    assert_match "↑ Dönüşüm oranı (%)", tablo
    assert_match "Karar süresi ort. (ms)", tablo
  end
end
