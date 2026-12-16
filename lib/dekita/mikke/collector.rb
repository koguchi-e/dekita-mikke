# frozen_string_literal: true

require 'date'

module Dekita
  module Mikke
    # 1日分の日報。body は AI に送らない部分を除いた本文
    Report = Data.define(:date, :body)

    # 指定した期間の日報（root/YYMM/MMDD.md）を集め、AI に送らない部分を除く
    class Collector
      FENCE = /\A\s*(`{3,}|~{3,})/
      IMPRESSION_HEADING = /\A#\s+感想\s*\z/
      LINK = /\[([^\]]*)\]\([^)]*\)/
      URL = %r{https?://\S+}

      # コードブロック、# 感想 以下、リンクの URL を取り除く
      # open_fence は開いたときの記号（"```" や "~~~~"）。コードブロックの外では nil
      def self.sanitize(text)
        open_fence = nil
        kept = []
        text.each_line do |line|
          was_in_code_block = open_fence
          open_fence = next_fence(line, open_fence)
          next if was_in_code_block || open_fence
          break if line.chomp.match?(IMPRESSION_HEADING)

          kept << remove_links(line)
        end
        kept.join
      end

      # この行を読んだあとの open_fence。外で開く行なら記号、中で閉じる行なら nil、それ以外は変わらない
      def self.next_fence(line, open_fence)
        return line[FENCE, 1] unless open_fence

        closing_fence?(line, open_fence) ? nil : open_fence
      end

      # 開いたときと同じ文字で、同じ長さ以上で、あとに空白しかない行だけが閉じる行
      def self.closing_fence?(line, open_fence)
        line.match?(/\A\s*#{Regexp.escape(open_fence[0])}{#{open_fence.size},}\s*\z/)
      end
      private_class_method :next_fence, :closing_fence?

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
