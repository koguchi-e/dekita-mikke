# frozen_string_literal: true

require 'date'

module Dekita
  module Mikke
    # 1日分の日報。body は AI に送らない部分を除いた本文
    Report = Data.define(:date, :body)

    # 指定した期間の日報（root/YYMM/MMDD.md）を集め、AI に送らない部分を除く
    class Collector
      FENCE = /\A\s*(```|~~~)/
      IMPRESSION_HEADING = /\A#\s+感想\s*\z/
      LINK = /\[([^\]]*)\]\([^)]*\)/
      URL = %r{https?://\S+}

      # コードブロック、# 感想 以下、リンクの URL を取り除く
      def self.sanitize(text)
        in_code_block = false
        kept = []
        text.each_line do |line|
          fence = line.match?(FENCE)
          in_code_block = !in_code_block if fence
          next if fence || in_code_block
          break if line.chomp.match?(IMPRESSION_HEADING)

          kept << remove_links(line)
        end
        kept.join
      end

      # [文字](URL) は文字だけを残し、裸の URL は消す
      def self.remove_links(line)
        line.gsub(LINK, '\1').gsub(URL, '')
      end
      private_class_method :remove_links

      def initialize(root:)
        raise ArgumentError, "日報フォルダが見つかりません: #{root}" unless Dir.exist?(root)

        @root = root
      end

      # period は :week（今日を含む7日）か :month（今日を含む1か月）
      def collect(today: Date.today, period: :week)
        date_range(today, period).filter_map do |date|
          path = path_for(date)
          next unless File.exist?(path)

          Report.new(date:, body: self.class.sanitize(File.read(path, encoding: 'UTF-8')))
        end
      end

      private

      def date_range(today, period)
        case period
        when :week then (today - 6)..today
        when :month then (today.prev_month + 1)..today
        else raise ArgumentError, "period は :week か :month を指定してください: #{period.inspect}"
        end
      end

      def path_for(date)
        File.join(@root, date.strftime('%y%m'), date.strftime('%m%d.md'))
      end
    end
  end
end
