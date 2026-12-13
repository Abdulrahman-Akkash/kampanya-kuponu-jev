# frozen_string_literal: true

# Kampanya Kuponu — Jev + TRIZ vaka çalışması (YZM379)
#   ruby uygulama.rb                 # oyun: sen ve Jev aynı sepete kupon seçer (5 tur)
#   ruby uygulama.rb oyun --tur 3
#   ruby uygulama.rb olc             # 5 koşu × 200 sepet, önce/sonra ölçüm tablosu
#   ruby uygulama.rb olc --jevsiz    # anahtar olmadan yalnızca Jev'siz politikalar
#   ruby uygulama.rb olc --readme    # tabloyu README'ye de yazar

require "optparse"
require_relative "lib/kupon"

secenekler = { komut: ARGV.first&.start_with?("-") ? "oyun" : (ARGV.shift || "oyun"),
               tur: 5, kosu: 5, sepet: 200, jevsiz: false, readme: false, is_parcacigi: 8 }
OptionParser.new do |o|
  o.banner = "Kullanım: ruby uygulama.rb [oyun|olc] [seçenekler]"
  o.on("--tur N", Integer, "oyun tur sayısı (5)") { secenekler[:tur] = it }
  o.on("--kosu N", Integer, "ölçüm koşu sayısı (5, en az 5)") { secenekler[:kosu] = it }
  o.on("--sepet N", Integer, "koşu başına sepet (200)") { secenekler[:sepet] = it }
  o.on("--paralel N", Integer, "eşzamanlı Jev çağrısı (8)") { secenekler[:is_parcacigi] = it }
  o.on("--jevsiz", "Jev politikasını atla") { secenekler[:jevsiz] = true }
  o.on("--readme", "ölçüm tablosunu README.md'ye yaz") { secenekler[:readme] = true }
end.parse!

kampanya = Kupon.kampanya

jev_politikasi = lambda do |adet|
  anahtar = Kupon::JevIstemcisi.anahtar_oku
  Kupon::JevPolitikasi.new(istemciler: Array.new(adet) { Kupon::JevIstemcisi.new(anahtar:) },
                           secenekler: Kupon.secenekler, esikler: kampanya.fetch(:esikler))
end

case secenekler[:komut]
in "oyun"
  sepetler = Kupon::SepetUretici.new(kampanya.fetch(:tipler), tohum: Process.clock_gettime(Process::CLOCK_REALTIME, :nanosecond))
                                .uret(secenekler[:tur])
  Kupon::Oyun.new(politika: jev_politikasi.(1), simulasyon: Kupon::Simulasyon.new(kampanya), sepetler:).oyna
in "olc"
  abort "Tek koşu gürültüdür: --kosu en az 5 olmalı." if secenekler[:kosu] < 5
  politikalar = [
    Kupon::SabitPolitika.new(:kupon_yok, ad: "Önce: kupon yok"),
    Kupon::SabitPolitika.new(:buyuk_kupon, ad: "Önce: herkese büyük kupon"),
    Kupon::KuralPolitikasi.new
  ]
  politikalar << jev_politikasi.(secenekler[:is_parcacigi]) unless secenekler[:jevsiz]
  begin
    satirlar = Kupon::Olcum.new(kampanya, politikalar:, kosu: secenekler[:kosu], sepet: secenekler[:sepet],
                                          is_parcacigi: secenekler[:is_parcacigi]).calistir
  rescue Kupon::JevHatasi => e
    abort "\n#{e.message}"
  end
  tablo = Kupon::Olcum.markdown(satirlar, kosu: secenekler[:kosu], sepet: secenekler[:sepet])
  puts "\n#{tablo}"
  Dir.mkdir(File.join(Kupon::KOK, "sonuclar")) unless Dir.exist?(File.join(Kupon::KOK, "sonuclar"))
  dosya = File.join(Kupon::KOK, "sonuclar", "olcum-#{Time.now.strftime("%Y%m%d-%H%M")}.md")
  File.write(dosya, "#{tablo}\n")
  puts "\nKaydedildi: #{dosya}"
  if secenekler[:readme]
    readme = File.join(Kupon::KOK, "README.md")
    metin = File.read(readme)
    yeni = metin.sub(/(<!-- OLCUM:BASLA -->\r?\n).*?(<!-- OLCUM:BITIR -->)/m) { "#{$1}#{tablo}\n#{$2}" }
    abort "README.md'de OLCUM işaretleri bulunamadı." if yeni == metin && !metin.include?(tablo)
    File.write(readme, yeni)
    puts "README.md güncellendi."
  end
else
  abort "Bilinmeyen komut: #{secenekler[:komut]}. Kullanım: ruby uygulama.rb [oyun|olc]"
end
