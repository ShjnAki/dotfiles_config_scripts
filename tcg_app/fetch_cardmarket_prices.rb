#!/usr/bin/env ruby
# frozen_string_literal: true

# Usage:
#   ruby scripts/fetch_cardmarket_prices.rb           # Magic (défaut)
#   ruby scripts/fetch_cardmarket_prices.rb pokemon   # Pokémon
#   ruby scripts/fetch_cardmarket_prices.rb all       # Both

require 'net/http'
require 'uri'
require 'json'
require 'fileutils'

PRICE_GUIDES = {
  magic:   'https://downloads.s3.cardmarket.com/productCatalog/priceGuide/price_guide_1.json',
  pokemon: 'https://downloads.s3.cardmarket.com/productCatalog/priceGuide/price_guide_6.json'
}.freeze

OUTPUT_DIR = File.expand_path('../tmp', __dir__)

def fetch(url)
  uri = URI(url)
  Net::HTTP.start(uri.host, uri.port, use_ssl: true, read_timeout: 60) do |http|
    response = http.get(uri.request_uri)
    raise "HTTP #{response.code} on #{url}" unless response.is_a?(Net::HTTPSuccess)
    response.body
  end
end

def fetch_game(game)
  url = PRICE_GUIDES[game]
  puts "\n[#{game}] Download from Cardmarket S3..."

  body = fetch(url)
  data = JSON.parse(body)

  count = data['priceGuides']&.size || 0
  puts "  #{count} Products — Created At #{data['createdAt']}"

  output_file = File.join(OUTPUT_DIR, "#{game}_prices.json")
  File.write(output_file, body)
  puts "  Saved : #{output_file} (#{body.bytesize / 1024} Ko)"
end

def run
  FileUtils.mkdir_p(OUTPUT_DIR)

  games = case ARGV[0]&.downcase
          when 'pokemon'  then [:pokemon]
          when 'all'      then PRICE_GUIDES.keys
          when nil, 'magic' then [:magic]
          else
            warn "Unrecognized Game '#{ARGV[0]}'. Options : magic, pokemon, all"
            exit 1
          end

  games.each { |game| fetch_game(game) }
  puts "\nFinish."
end

run
