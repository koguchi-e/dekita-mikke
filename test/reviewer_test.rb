# frozen_string_literal: true

require 'test_helper'

class ReviewerTest < Minitest::Test
  # RubyLLM の Chat の代わり。API は呼ばず、渡された schema と prompt を覚えておく
  class FakeChat
    Response = Data.define(:parsed)

    attr_reader :schema, :prompt

    def initialize(result: nil, error: nil)
      @result = result
      @error = error
    end

    def with_schema(schema)
      @schema = schema
      self
    end

    def ask(prompt)
      @prompt = prompt
      raise @error if @error

      Response.new(parsed: @result)
    end
  end

  REPORTS = [Dekita::Mikke::Report.new(date: Date.new(2026, 12, 14), body: "line.gsub(LINK, '\\1')\n")].freeze
  STATS = Dekita::Mikke::Stats.new(days: 6, done_tasks: 12)

  def test_build_prompt_keeps_backslash_one_in_reports
    prompt = Dekita::Mikke::Reviewer.build_prompt(reports: REPORTS, stats: STATS)

    assert_includes prompt, "===== 2026-12-14 =====\nline.gsub(LINK, '\\1')\n"
  end

  def test_build_prompt_fills_stats_and_leaves_no_placeholder
    prompt = Dekita::Mikke::Reviewer.build_prompt(reports: REPORTS, stats: STATS)

    assert_includes prompt, '日報を書いた日数：6日'
    assert_includes prompt, '件数：12件'
    refute_match(/\{\{\w+\}\}/, prompt)
  end

  def test_review_returns_parsed_hash_and_sends_schema
    result = { 'growth' => [], 'praise' => [], 'gratitude' => [] }
    chat = FakeChat.new(result:)

    assert_equal result, reviewer(chat).review(reports: REPORTS, stats: STATS)
    assert_equal Dekita::Mikke::Reviewer::SCHEMA, chat.schema
    assert_includes chat.prompt, '===== 2026-12-14 ====='
  end

  def test_raises_when_api_key_is_missing
    error = assert_raises(Dekita::Mikke::Reviewer::Error) { Dekita::Mikke::Reviewer.new(api_key: nil) }

    assert_includes error.message, 'ANTHROPIC_API_KEY'
  end

  def test_raises_when_api_key_is_blank
    assert_raises(Dekita::Mikke::Reviewer::Error) { Dekita::Mikke::Reviewer.new(api_key: '  ') }
  end

  def test_rate_limit_error_becomes_japanese_message
    chat = FakeChat.new(error: RubyLLM::RateLimitError.new)
    error = assert_raises(Dekita::Mikke::Reviewer::Error) { reviewer(chat).review(reports: REPORTS, stats: STATS) }

    assert_includes error.message, '利用上限'
  end

  def test_other_ruby_llm_error_becomes_general_message
    chat = FakeChat.new(error: RubyLLM::ServerError.new)
    error = assert_raises(Dekita::Mikke::Reviewer::Error) { reviewer(chat).review(reports: REPORTS, stats: STATS) }

    assert_includes error.message, 'エラーが起きました'
  end

  def test_connection_failure_becomes_japanese_message
    chat = FakeChat.new(error: Faraday::ConnectionFailed.new('down'))
    error = assert_raises(Dekita::Mikke::Reviewer::Error) { reviewer(chat).review(reports: REPORTS, stats: STATS) }

    assert_includes error.message, 'ネットワーク'
  end

  private

  def reviewer(chat)
    Dekita::Mikke::Reviewer.new(api_key: 'dummy', chat:)
  end
end
