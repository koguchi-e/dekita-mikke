# frozen_string_literal: true

require 'optparse'

module Dekita
  module Mikke
    # dekita コマンド。日報を集めて AI に送り、照合できた項目だけを文章で表示する
    class CLI
      # 使い方の誤りや設定の不足など、メッセージを出して終了するときのエラー
      class Error < StandardError; end

      USAGE = '使い方: dekita review'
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
        parse(argv)
        reports = collect
        result = (@reviewer || Reviewer.new).review(reports:, stats: Stats.from(reports))
        show(result, reports)
        0
      rescue Error, Reviewer::Error, ArgumentError => e
        @err.puts e.message
        1
      end

      private

      # 期間を選ぶオプションは持たない。期間は collector.rb が日報の数から決める
      # argv は変更しないよう、複製してから読む
      def parse(argv)
        args = argv.dup
        OptionParser.new.parse!(args)
        raise Error, USAGE unless args == ['review']
      rescue OptionParser::ParseError => e
        raise Error, "知らないオプションです: #{e.args.join(' ')}\n#{USAGE}"
      end

      def collect
        root = @env.fetch('DEKITA_REPORTS_DIR', '').strip
        raise Error, '環境変数 DEKITA_REPORTS_DIR に、日報フォルダの場所を設定してください' if root.empty?

        reports = Collector.new(root: File.expand_path(root)).collect(today: @today)
        raise Error, '日報が見つかりませんでした' if reports.empty?

        reports
      end

      # さかのぼったときは1か月より長くなるので、見出しに期間を書かない
      def show(result, reports)
        verified, any_unverified = verify(result, reports)

        section('🌱 成長', verified['growth'].map { |item| growth_lines(item) })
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
