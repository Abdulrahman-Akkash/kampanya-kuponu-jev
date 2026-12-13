# frozen_string_literal: true

require_relative "test_helper"

# Karar ayrıştırma + "Hiçbiri" + koşulda ayırma (ağa çıkmadan).
class KararTest < Minitest::Test
  include TestYardimcisi

  def ayristir(yanit) = Kupon::KararAyristirici.ayristir(yanit, min_guven: 0.45, kotuye_esik: 0.60)

  def test_normal_dagilim_en_yuksek_olasiligi_secer
    sonuc = ayristir(jev_yaniti({ buyuk_kupon: 0.1, kucuk_kupon: 0.7, kupon_yok: 0.15, hicbiri: 0.05 }))
    assert_equal :kucuk_kupon, sonuc[:eylem]
    assert_equal :model, sonuc[:neden]
    assert_in_delta 0.7, sonuc[:guven]
    assert_in_delta 2.25e-05, sonuc[:maliyet_usd]
  end

  def test_model_hicbiri_derse_cevap_uydurulmaz
    karar = Kupon::Karar.new(**ayristir(jev_yaniti({ buyuk_kupon: 0.1, kucuk_kupon: 0.1, kupon_yok: 0.1, hicbiri: 0.7 })))
    assert_equal :hicbiri, karar.eylem
    assert_predicate karar, :insana_mi?
    assert_equal :kupon_yok, karar.uygulanan, "Hiçbiri durumunda otomatik kupon gösterilmemeli"
  end

  def test_dusuk_guvende_karar_insana_birakilir
    sonuc = ayristir(jev_yaniti({ buyuk_kupon: 0.30, kucuk_kupon: 0.35, kupon_yok: 0.25, hicbiri: 0.10 }))
    assert_equal :hicbiri, sonuc[:eylem]
    assert_equal :dusuk_guven, sonuc[:neden]
  end

  def test_kotuye_kullanim_supheside_kupon_engellenir
    sonuc = ayristir(jev_yaniti({ buyuk_kupon: 0.9, kucuk_kupon: 0.05, kupon_yok: 0.05, hicbiri: 0.0 }, kotuye: 0.85))
    assert_equal :kupon_yok, sonuc[:eylem]
    assert_equal :kotuye_kullanim, sonuc[:neden]
    assert_in_delta 0.85, sonuc[:kotuye_p]
  end

  def test_kotuye_kullanim_sorusu_yoksa_yine_calisir
    yanit = jev_yaniti({ buyuk_kupon: 0.8, kucuk_kupon: 0.1, kupon_yok: 0.1, hicbiri: 0.0 })
    yanit[:answers].delete(:kotuye_kullanim)
    sonuc = ayristir(yanit)
    assert_equal :buyuk_kupon, sonuc[:eylem]
    assert_nil sonuc[:kotuye_p]
  end

  def test_tanimsiz_secenek_uydurulmaz
    sonuc = ayristir(jev_yaniti({ bedava_kargo: 0.9, kupon_yok: 0.1 }))
    assert_equal :hicbiri, sonuc[:eylem]
  end

  def test_beklenmeyen_yanit_sekli_gurultulu_duser
    assert_raises(NoMatchingPatternError) { ayristir({ answers: {} }) }
    assert_raises(NoMatchingPatternError) { ayristir({ answers: { kupon: { probabilities: {} } } }) }
  end

  def test_api_hata_mesaji_jev_hatasina_cevrilir
    hata = assert_raises(Kupon::JevHatasi) { ayristir({ error: { message: "rate limit" } }) }
    assert_match "rate limit", hata.message
  end
end
