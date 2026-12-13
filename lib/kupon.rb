# frozen_string_literal: true

require "yaml"
require_relative "kupon/sepet"
require_relative "kupon/jev_istemcisi"
require_relative "kupon/karar"
require_relative "kupon/politika"
require_relative "kupon/simulasyon"
require_relative "kupon/olcum"
require_relative "kupon/oyun"

module Kupon
  KOK = File.expand_path("..", __dir__)

  module_function

  def veri(ad) = YAML.safe_load_file(File.join(KOK, "data", "#{ad}.yml"), symbolize_names: true)

  # YAML'daki tip adları ve indirim anahtarları sembol olarak kullanılır.
  def kampanya
    k = veri("kampanya")
    k.merge(tipler: k.fetch(:tipler).transform_keys(&:to_sym))
  end

  def secenekler = veri("secenekler")
end
