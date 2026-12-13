# frozen_string_literal: true

require "net/http"
require "json"
require "openssl"
require "uri"

module Kupon
  class JevHatasi < StandardError; end
  class AgHatasi < JevHatasi; end

  # TRIZ #24 Aracı: sağlayıcı değişirse yalnızca bu sınıf değişir.
  # Jev (TypeSafe "System One" karar modeli) metin üretmez; seçeneklere olasılık döndürür.
  # Belge: https://docs.aimlapi.com/api-references/decision-models/typesafe/jev
  class JevIstemcisi
    ADRES = URI("https://api.aimlapi.com/v1/decisions")
    AG_HATALARI = [Net::OpenTimeout, Net::ReadTimeout, SocketError, IOError, EOFError,
                   Errno::ECONNREFUSED, Errno::ECONNRESET, OpenSSL::SSL::SSLError].freeze

    def self.anahtar_oku(ortam = ENV)
      ortam.fetch("JEV_API_KEY") do
        abort <<~MESAJ
          JEV_API_KEY tanımlı değil. Jev kararları için AIMLAPI anahtarı gerekir.
            PowerShell : $env:JEV_API_KEY = "..."
            bash       : export JEV_API_KEY="..."
          Anahtarı koda, README'ye veya git geçmişine yazmayın.
          Jev'siz ölçüm için: ruby uygulama.rb olc --jevsiz
        MESAJ
      end
    end

    # baglanti_fabrikasi: testte ağa çıkmayan sahte bağlantı verilir (ördek tipleme: #request).
    # bekle: geçici hatada (429/5xx) bekleme; testte anında dönen lambda verilir.
    def initialize(anahtar:, model: "typesafe/jev", zaman_asimi: 15, deneme_hakki: 4, baglanti_fabrikasi: nil,
                   bekle: ->(sn) { sleep(sn) })
      @anahtar = anahtar
      @model = model
      @deneme_hakki = deneme_hakki
      @bekle = bekle
      @baglanti_fabrikasi = baglanti_fabrikasi || lambda do
        Net::HTTP.start(ADRES.host, ADRES.port, use_ssl: true, open_timeout: zaman_asimi, read_timeout: zaman_asimi)
      end
    end

    # durum: Jev'e giden metin, sorular: { anahtar => {type:, instructions:, criteria:} }
    # Dönüş: symbolize edilmiş JSON yanıtı (answers, usage, meta...)
    def sor(durum, sorular)
      govde = JSON.generate({ model: @model, state: durum, questions: sorular })
      deneme = 0
      begin
        deneme += 1
        yanit = baglanti.request(istek(govde))
        cevir(yanit)
      rescue *AG_HATALARI => e
        @baglanti = nil
        retry if deneme < @deneme_hakki
        raise AgHatasi, "Jev'e ulaşılamadı (#{e.class}). İnternet bağlantınızı kontrol edin."
      rescue GeciciHata => e
        if deneme < @deneme_hakki
          @bekle.call(0.5 * 2**(deneme - 1)) # 0,5 s, 1 s, 2 s: hız sınırına saygılı geri çekilme
          retry
        end
        raise JevHatasi, "Jev #{@deneme_hakki} denemede de yanıt vermedi (#{e.message})."
      end
    end

    # 429 (hız sınırı) ve 5xx: yeniden denemeye değer geçici hata.
    class GeciciHata < JevHatasi; end

    private

    # Kalıcı bağlantı: her kararda yeniden TLS el sıkışması yapılmaz (karar süresi düşer).
    def baglanti = (@baglanti ||= @baglanti_fabrikasi.call)

    def istek(govde)
      Net::HTTP::Post.new(ADRES).tap do
        it["Authorization"] = "Bearer #{@anahtar}"
        it["Content-Type"] = "application/json"
        it.body = govde
      end
    end

    def cevir(yanit)
      case yanit
      in Net::HTTPSuccess
        begin
          JSON.parse(yanit.body, symbolize_names: true)
        rescue JSON::ParserError
          raise JevHatasi, "Jev'den JSON olmayan yanıt geldi: #{yanit.body.to_s[0, 120]}"
        end
      in Net::HTTPUnauthorized | Net::HTTPForbidden
        raise JevHatasi, "Jev anahtarı reddedildi (HTTP #{yanit.code}). JEV_API_KEY değerini kontrol edin."
      in Net::HTTPTooManyRequests | Net::HTTPServerError
        raise GeciciHata, "HTTP #{yanit.code}"
      else
        raise JevHatasi, "Jev HTTP #{yanit.code}: #{yanit.body.to_s[0, 300]}"
      end
    end
  end
end
