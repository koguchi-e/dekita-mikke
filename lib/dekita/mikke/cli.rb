# frozen_string_literal: true

require 'optparse'

module Dekita
  module Mikke
    # dekita コマンド。日報を集めて AI に送り、照合できた項目だけを文章で表示する
    class CLI
      # 使い方の誤りや設定の不足など、メッセージを出して終了するときのエラー
      class Error < StandardError; end

      USAGE = '使い方: dekita review [--month]'
      UNVERIFIED_NOTE = '日報と照合できなかった項目は表示していません'

      # env・out・err・today・reviewer は、テストで差し替えるためのもの
      def initialize(env: ENV, out: $stdout, err: $stderr, today: Date.today, reviewer: nil)
        @env = env
        @out = out
        @err = err
        @today = today
        @reviewer = reviewer
      end

      # 終了コードを返す。成功なら 0、エラーなら 1
      def run(argv)
        period = parse(argv)
        reports = collect(period)
        result = (@reviewer || Reviewer.new).review(reports:, stats: Stats.from(reports))
        show(result, reports, period)
        0
      rescue Error, Reviewer::Error, ArgumentError => e
        @err.puts e.message
        1
      end

      private

      # argv は変更しないよう、複製してから読む
      def parse(argv)
        args = argv.dup
        month = false
        OptionParser.new { |opts| opts.on('--month') { month = true } }.parse!(args)
        raise Error, USAGE unless args == ['review']

        month ? :month : :week
      rescue OptionParser::ParseError => e
        raise Error, "知らないオプションです: #{e.args.join(' ')}\n#{USAGE}"
      end

      def collect(period)
        root = @env.fetch('DEKITA_REPORTS_DIR', '').strip
        raise Error, '環境変数 DEKITA_REPORTS_DIR に、日報フォルダの場所を設定してください' if root.empty?

        reports = Collector.new(root: File.expand_path(root)).collect(today: @today, period:)
        raise Error, 'この期間の日報が見つかりませんでした' if reports.empty?

        reports
      end

      def show(result, reports, period)
        verified, any_unverified = verify(result, reports)

        section(period == :month ? '🌱 今月の成長' : '🌱 今週の成長', verified['growth'].map { |item| growth_lines(item) })
        section('👏 褒めポイント', verified['praise'].map { |item| item_lines(item) })
        section('🙏 感謝できる出来事', verified['gratitude'].map { |item| item_lines(item) })
        @out.puts UNVERIFIED_NOTE if any_unverified
      end

      # 照合できた項目を種類ごとにまとめた Hash と、照合できなかった項目があったかどうかを返す
      def verify(result, reports)
        verifier = Verifier.new
        split = {
          'growth' => verifier.split_verified_growth(reports, Array(result['growth'])),
          'praise' => verifier.split_verified(reports, Array(result['praise'])),
          'gratitude' => verifier.split_verified(reports, Array(result['gratitude']))
        }
        [split.transform_values(&:first), split.values.any? { |_verified, unverified| unverified.any? }]
      end

      # 照合できた項目が0件なら、見出しごと表示しない
      def section(heading, items)
        return if items.empty?

        @out.puts heading, ''
        items.each { |lines| @out.puts lines, '' }
      end

      def growth_lines(item)
        ["  #{item['text']}",
         "    前：#{quote_line(item['before'])}",
         "    今：#{quote_line(item['after'])}"]
      end

      def item_lines(item)
        ["  #{item['text']}", "    #{quote_line(item)}"]
      end

      # 照合済みの項目だけを表示するので、date は日報の日付と同じ YYYY-MM-DD の形になっている
      def quote_line(source)
        "「#{source['quote'].strip}」（#{Date.iso8601(source['date']).strftime('%-m/%-d')}）"
      end
    end
  end
end
