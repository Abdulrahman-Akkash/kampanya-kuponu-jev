# frozen_string_literal: true

require_relative "test_helper"

# Sahte bağlantı: Net::HTTP ile aynı "ördek" (#request). Ağa çıkmaz.
class SahteBaglanti
  attr_reader :istekler

  def initialize(*yanitlar) = (@yanitlar = yanitlar; @istekler = [])

  def request(istek)
    @istekler << istek
    y = @yanitlar.shift
    y.is_a?(Exception) ? raise(y) : y
  end
end

class SahteOK < Net::HTTPOK
  def initialize(govde) = (super("1.1", "200", "OK"); @govde = govde)
  def body = @govde
end

class SahteYetkisiz < Net::HTTPUnauthorized
  def initialize = super("1.1", "401", "Unauthorized")
  def body = '{"message":"invalid key"}'
end

class SahteHizSiniri < Net::HTTPTooManyRequests
  def initialize = super("1.1", "429", "Too Many Requests")
  def body = ""
end

class SahteSunucuHatasi < Net::HTTPServiceUnavailable
  def initialize = super("1.1", "503", "Service Unavailable")
  def body = ""
end

class JevTest < Minitest::Test
  include TestYardimcisi

  def istemci(baglanti, beklemeler = [])
    Kupon::JevIstemcisi.new(anahtar: "test-anahtari", baglanti_fabrikasi: -> { baglanti },
                            bekle: ->(sn) { beklemeler << sn })
  end

  def test_hiz_sinirinda_geri_cekilip_yeniden_dener
    beklemeler = []
    baglanti = SahteBaglanti.new(SahteHizSiniri.new, SahteHizSiniri.new, SahteOK.new('{"answers":{}}'))
    assert_equal({ answers: {} }, istemci(baglanti, beklemeler).sor("x", {}))
    assert_equal [0.5, 1.0], beklemeler
  end

  def test_surekli_sunucu_hatasinda_anlasilir_hata
    baglanti = SahteBaglanti.new(*Array.new(4) { SahteSunucuHatasi.new })
    hata = assert_raises(Kupon::JevHatasi) { istemci(baglanti).sor("x", {}) }
    assert_match "4 denemede", hata.message
    assert_equal 4, baglanti.istekler.size
  end

  def test_json_olmayan_yanit_anlasilir_hata_verir
    hata = assert_raises(Kupon::JevHatasi) { istemci(SahteBaglanti.new(SahteOK.new("<html>"))).sor("x", {}) }
    assert_match "JSON olmayan", hata.message
  end

  def test_istek_belgedeki_sozlesmeye_uyar
    baglanti = SahteBaglanti.new(SahteOK.new(JSON.generate(jev_yaniti({ kupon_yok: 1.0 }))))
    sorular = Kupon::Sorular.kur(Kupon.secenekler)
    yanit = istemci(baglanti).sor("Sepet tutarı: 100 TL", sorular)

    istek = baglanti.istekler.first
    assert_equal "/v1/decisions", istek.path
    assert_equal "Bearer test-anahtari", istek["Authorization"]
    govde = JSON.parse(istek.body, symbolize_names: true)
    assert_equal "typesafe/jev", govde[:model]
    assert_equal "choice", govde.dig(:questions, :kupon, :type)
    assert_equal %i[buyuk_kupon kucuk_kupon kupon_yok hicbiri], govde.dig(:questions, :kupon, :criteria).keys
    assert_equal "noul", govde.dig(:questions, :kotuye_kullanim, :type)
    assert_equal({ kupon_yok: 1.0 }, yanit.dig(:answers, :kupon, :probabilities))
  end

  def test_gecersiz_anahtar_anlasilir_hata_verir
    hata = assert_raises(Kupon::JevHatasi) { istemci(SahteBaglanti.new(SahteYetkisiz.new)).sor("x", {}) }
    assert_match "JEV_API_KEY", hata.message
  end

  def test_ag_hatasinda_yeniden_dener_sonra_anlasilir_hata
    baglanti = SahteBaglanti.new(*Array.new(4) { Net::ReadTimeout.new })
    hata = assert_raises(Kupon::AgHatasi) { istemci(baglanti).sor("x", {}) }
    assert_equal 4, baglanti.istekler.size
    assert_instance_of Net::ReadTimeout, hata.cause
  end

  def test_ag_hatasindan_sonra_basarili_deneme
    baglanti = SahteBaglanti.new(Errno::ECONNRESET.new, SahteOK.new('{"answers":{}}'))
    assert_equal({ answers: {} }, istemci(baglanti).sor("x", {}))
  end

  def test_anahtar_yoksa_program_anlasilir_mesajla_durur
    _, hata = capture_io do
      assert_raises(SystemExit) { Kupon::JevIstemcisi.anahtar_oku({}) }
    end
    assert_match "JEV_API_KEY tanımlı değil", hata
  end

  def test_anahtar_ortamdan_okunur
    assert_equal "abc", Kupon::JevIstemcisi.anahtar_oku({ "JEV_API_KEY" => "abc" })
  end

  def test_jev_politikasi_sahte_modelle_karar_ve_sure_uretir
    sahte = SahteJev.new(jev_yaniti({ buyuk_kupon: 0.75, kucuk_kupon: 0.1, kupon_yok: 0.1, hicbiri: 0.05 }))
    politika = Kupon::JevPolitikasi.new(istemciler: [sahte], secenekler: Kupon.secenekler,
                                        esikler: kampanya.fetch(:esikler))
    karar = politika.karar_ver(sepet)
    assert_equal :buyuk_kupon, karar.eylem
    assert_operator karar.ms, :>=, 0
    assert_match "Sepet tutarı: 1000.00 TL", sahte.cagrilar.first.first
    refute_match "kararsiz", sahte.cagrilar.first.first, "Gizli tip Jev'e sızmamalı"
  end
end
