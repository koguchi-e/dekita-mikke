# frozen_string_literal: true

require 'json'
require 'ruby_llm'

module Dekita
  module Mikke
    # 日報と数値をプロンプトに埋め込んで Claude に送り、JSON を Hash で受け取る
    class Reviewer
      # 利用する側が rescue しやすいよう、このクラスで起きる失敗はすべてこのエラーにする
      class Error < StandardError; end

      MODEL = 'claude-sonnet-5-5'
      PROMPT_PATH = File.expand_path('../../../prompts/review.md', __dir__)

      QUOTE = { date: { type: 'string' }, quote: { type: 'string' } }.freeze
      ITEM = { type: 'object', properties: { text: { type: 'string' }, **QUOTE },
               required: %w[text date quote], additionalProperties: false }.freeze
      GROWTH = { type: 'object',
                 properties: { text: { type: 'string' },
                               before: { type: 'object', properties: QUOTE, required: %w[date quote],
                                         additionalProperties: false },
                               after: { type: 'object', properties: QUOTE, required: %w[date quote],
                                        additionalProperties: false } },
                 required: %w[text before after], additionalProperties: false }.freeze
      SCHEMA = { name: 'review',
                 schema: { type: 'object',
                           properties: { growth: { type: 'array', items: GROWTH },
                                         praise: { type: 'array', items: ITEM },
                                         gratitude: { type: 'array', items: ITEM } },
                           required: %w[growth praise gratitude], additionalProperties: false } }.freeze

      # 上から順に is_a? で調べるので、親クラスの RubyLLM::Error は最後に置く
      ERROR_MESSAGES = {
        RubyLLM::UnauthorizedError => 'APIキーが正しくありません。ANTHROPIC_API_KEY を確認してください',
        RubyLLM::RateLimitError => '利用上限に達しました。少し時間をおいてから、もう一度実行してください',
        RubyLLM::PaymentRequiredError => 'APIの残高が足りません。Anthropic のコンソールで確認してください',
        Faraday::ConnectionFailed => 'AIとの通信に失敗しました。ネットワークを確認してください',
        Faraday::TimeoutError => 'AIからの返事が時間内に届きませんでした。もう一度実行してください',
        RubyLLM::Error => 'AIとの通信でエラーが起きました。時間をおいて、もう一度実行してください'
      }.freeze

      # reports は Report の配列、stats は Stats。日報は日付の区切り行を付けてつなぐ
      def self.build_prompt(reports:, stats:)
        body = reports.map { |report| "===== #{report.date} =====\n#{report.body}" }.join("\n")
        # ブロックで渡すと、置き換え後の文字列の \1 などを特別扱いせず、そのまま入れる
        File.read(PROMPT_PATH, encoding: 'UTF-8')
            .sub('{{days}}') { stats.days.to_s }
            .sub('{{done_tasks}}') { stats.done_tasks.to_s }
            .sub('{{reports}}') { body }
      end

      # chat は テストで偽物を渡すためのもの。省略すると RubyLLM の本物を使う
      def initialize(api_key: ENV.fetch('ANTHROPIC_API_KEY', nil), chat: nil)
        raise Error, 'ANTHROPIC_API_KEY を設定してください' if api_key.to_s.strip.empty?

        @chat = chat || RubyLLM.context { |config| config.anthropic_api_key = api_key }.chat(model: MODEL)
      end

      def review(reports:, stats:)
        @chat.with_schema(SCHEMA).ask(self.class.build_prompt(reports:, stats:)).parsed
      rescue *ERROR_MESSAGES.keys => e
        raise Error, ERROR_MESSAGES.find { |klass, _| e.is_a?(klass) }.last
      rescue JSON::ParserError
        raise Error, 'AIの返事を JSON として読めませんでした。もう一度実行してください'
      end
    end
  end
end
