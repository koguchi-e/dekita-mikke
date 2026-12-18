# frozen_string_literal: true

require 'test_helper'
require 'stringio'

class CliTest < Minitest::Test
  FIXTURES = File.expand_path('fixtures', __dir__)

  # Reviewer の代わり。API は呼ばず、決まった結果を返す
  FakeReviewer = Struct.new(:result) do
    def review(reports:, stats:) # rubocop:disable Lint/UnusedMethodArgument
      result
    end
  end

  # 引用はどれも test/fixtures/2612 の架空の日報に書かれている
  GROWTH = { 'text' => '日報の読み込みから照合へ進んでいます。',
             'before' => { 'date' => '2026-12-08', 'quote' => '開発（日報の読み込み）' },
             'after' => { 'date' => '2026-12-14', 'quote' => '開発（照合の実装）' } }.freeze
  PRAISE = { 'text' => '照合の実装に取り組みました。', 'date' => '2026-12-14', 'quote' => '開発（照合の実装）' }.freeze
  PARAPHRASED = { 'text' => '言い換えた項目', 'date' => '2026-12-14', 'quote' => '照合を実装できました' }.freeze

  def test_shows_only_verified_items
    out = run_cli(result('growth' => [GROWTH], 'praise' => [PRAISE, PARAPHRASED]))

    assert_includes out, "🌱 今週の成長\n\n  日報の読み込みから照合へ進んでいます。\n    前：「開発（日報の読み込み）」（12/8）\n"
    assert_includes out, "👏 褒めポイント\n\n  照合の実装に取り組みました。\n    「開発（照合の実装）」（12/14）\n"
    refute_includes out, '言い換えた項目'
  end

  def test_adds_note_only_when_some_items_are_not_verified
    assert_includes run_cli(result('praise' => [PRAISE, PARAPHRASED])), Dekita::Mikke::CLI::UNVERIFIED_NOTE
    refute_includes run_cli(result('praise' => [PRAISE])), Dekita::Mikke::CLI::UNVERIFIED_NOTE
  end

  def test_hides_heading_without_verified_items
    out = run_cli(result('praise' => [PRAISE]))

    refute_includes out, '🌱'
    refute_includes out, '🙏'
  end

  def test_month_option_changes_growth_heading
    assert_includes run_cli(result('growth' => [GROWTH]), argv: %w[review --month]), '🌱 今月の成長'
  end

  def test_fails_without_reports_dir
    assert_failure(/DEKITA_REPORTS_DIR/, env: {})
  end

  def test_fails_when_no_reports_in_period
    assert_failure(/日報が見つかりませんでした/, today: Date.new(2026, 1, 1))
  end

  def test_fails_with_unknown_command_or_option
    assert_failure(/使い方/, argv: %w[hello])
    assert_failure(/知らないオプション/, argv: %w[review --year])
  end

  def test_fails_with_reviewer_error_message
    reviewer = Object.new
    def reviewer.review(**) = raise(Dekita::Mikke::Reviewer::Error, '利用上限に達しました')

    assert_failure(/利用上限/, reviewer:)
  end

  private

  def result(items)
    { 'growth' => [], 'praise' => [], 'gratitude' => [] }.merge(items)
  end

  def cli(out: StringIO.new, err: StringIO.new, env: { 'DEKITA_REPORTS_DIR' => FIXTURES },
          today: Date.new(2026, 12, 14), reviewer: FakeReviewer.new(result({})))
    Dekita::Mikke::CLI.new(env:, out:, err:, today:, reviewer:)
  end

  def run_cli(result, argv: %w[review])
    out = StringIO.new

    assert_equal 0, cli(out:, reviewer: FakeReviewer.new(result)).run(argv)
    out.string
  end

  def assert_failure(message, argv: %w[review], **)
    err = StringIO.new

    assert_equal 1, cli(err:, **).run(argv)
    assert_match message, err.string
  end
end
