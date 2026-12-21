# frozen_string_literal: true

require 'date'

module Dekita
  module Mikke
    # 1日分の日報。body は AI に送らない部分を除いた本文
    Report = Data.define(:date, :body)

    # 日報（YYMM/MMDD.md）を集め、AI に送らない部分を除く
    class Collector
      # 「前」と「今」を比べるのに必要な日報の数。直近1か月にこれより少なければ、古い日報をさかのぼる
      MIN_REPORTS = 5
      REPORT_GLOB = '**/[0-9][0-9][0-9][0-9]/[0-9][0-9][0-9][0-9].md'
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

      # 今日を含む1か月の日報を、日付順に返す。
      # その1か月に MIN_REPORTS 件より少なければ、それより前の日報もさかのぼり、新しいほうから MIN_REPORTS 件を返す
      def collect(today: Date.today)
        reports = report_paths.select { |date, _path| date <= today }.sort_by(&:first)
        month = reports.select { |date, _path| date > today.prev_month }
        chosen = month.size >= MIN_REPORTS ? month : reports.last(MIN_REPORTS)
        chosen.map { |date, path| Report.new(date:, body: self.class.sanitize(File.read(path, encoding: 'UTF-8'))) }
      end

      private

      # 日報フォルダの中を深さに関係なく探す（old/ などに移した日報も見つけるため）。
      # 同じ日付の日報が2か所にあれば、最初に見つかった1つだけを使う
      def report_paths
        Dir.glob(REPORT_GLOB, base: @root).sort.filter_map do |relative|
          date = date_from(relative)
          [date, File.join(@root, relative)] if date
        end.uniq(&:first)
      end

      # "old/2609/0930.md" → 2026-09-30。日付として正しくない名前や、フォルダとファイルで月が違うものは nil
      def date_from(relative)
        yymm, mmdd = relative.delete_suffix('.md').split('/').last(2)
        date = Date.new(2000 + yymm[0, 2].to_i, mmdd[0, 2].to_i, mmdd[2, 2].to_i)
        date if yymm[2, 2] == mmdd[0, 2]
      rescue Date::Error
        nil
      end
    end
  end
end
