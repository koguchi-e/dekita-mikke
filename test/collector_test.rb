# frozen_string_literal: true

require 'test_helper'
require 'tmpdir'
require 'fileutils'

class CollectorTest < Minitest::Test
  FIXTURES = File.expand_path('fixtures', __dir__)

  # --- test/fixtures を使うテスト ---

  def test_week_collects_existing_reports_in_date_order
    reports = Dekita::Mikke::Collector.new(root: FIXTURES).collect(today: Date.new(2026, 12, 14), period: :week)

    assert_equal([8, 9, 11, 12, 13, 14], reports.map { |r| r.date.day })
  end

  def test_month_does_not_include_report_from_half_year_ago
    reports = Dekita::Mikke::Collector.new(root: FIXTURES).collect(today: Date.new(2026, 12, 14), period: :month)

    assert_equal 6, reports.size
    refute(reports.any? { |r| r.date.month == 6 })
  end

  # --- 一時フォルダを使う期間の境界のテスト ---

  def test_week_across_year_boundary
    with_reports(Date.new(2025, 12, 26), Date.new(2025, 12, 27), Date.new(2026, 1, 2)) do |root|
      dates = collect_dates(root, today: Date.new(2026, 1, 2), period: :week)

      assert_equal [Date.new(2025, 12, 27), Date.new(2026, 1, 2)], dates
    end
  end

  def test_week_across_month_boundary
    with_reports(Date.new(2026, 2, 22), Date.new(2026, 2, 23), Date.new(2026, 3, 1)) do |root|
      dates = collect_dates(root, today: Date.new(2026, 3, 1), period: :week)

      assert_equal [Date.new(2026, 2, 23), Date.new(2026, 3, 1)], dates
    end
  end

  def test_month_boundary
    with_reports(Date.new(2026, 11, 15), Date.new(2026, 11, 16), Date.new(2026, 12, 15)) do |root|
      dates = collect_dates(root, today: Date.new(2026, 12, 15), period: :month)

      assert_equal [Date.new(2026, 11, 16), Date.new(2026, 12, 15)], dates
    end
  end

  def test_returns_empty_array_when_no_reports_in_period
    with_reports do |root|
      assert_empty collect_dates(root, today: Date.new(2026, 12, 15), period: :week)
    end
  end

  def test_raises_when_root_does_not_exist
    assert_raises(ArgumentError) { Dekita::Mikke::Collector.new(root: File.join(FIXTURES, 'no_such_dir')) }
  end

  def test_raises_when_period_is_invalid
    assert_raises(ArgumentError) do
      Dekita::Mikke::Collector.new(root: FIXTURES).collect(today: Date.new(2026, 12, 14), period: :year)
    end
  end

  # --- 除外処理のテスト ---

  def test_sanitize_removes_impression_section
    body = sanitized('2612/1211.md')

    refute_includes body, '状態を変数で持つ書き方を、ヒントから自分で組み立てられた'
  end

  def test_sanitize_does_not_stop_at_impression_heading_inside_code_block
    body = sanitized('2612/1211.md')

    assert_includes body, '## start_with? は複数の候補を受け取れる'
    assert_includes body, '## 見出しで日報を区切る'
  end

  def test_sanitize_removes_code_blocks
    body = sanitized('2612/1211.md')

    refute_includes body, 'in_code_block = !in_code_block'
    refute_includes body, '## これはコードブロックの中なので'
    refute(body.each_line.any? { |line| line.start_with?('```') })
  end

  def test_sanitize_keeps_inline_code_with_backticks
    assert_includes sanitized('2612/1211.md'), '`line.start_with?("```", "~~~")`'
  end

  def test_sanitize_keeps_link_text_and_removes_url
    body = sanitized('2612/1211.md')

    assert_includes body, '参考にした記事：Markdown の書き方'
    refute_includes body, 'example.com'
  end

  def test_sanitize_removes_bare_url
    assert_equal "詳しくは  を見る\n", Dekita::Mikke::Collector.sanitize("詳しくは https://example.com/a を見る\n")
  end

  def test_sanitize_does_not_close_backtick_block_with_tildes
    assert_equal "本文\n", Dekita::Mikke::Collector.sanitize("```\n~~~~~~ ← 線\nコード\n```\n本文\n")
  end

  def test_sanitize_does_not_close_with_fence_followed_by_text
    assert_equal "本文\n", Dekita::Mikke::Collector.sanitize("```ruby\n```ruby\nコード\n```\n本文\n")
  end

  def test_sanitize_does_not_close_four_backtick_block_with_three
    assert_equal "本文\n", Dekita::Mikke::Collector.sanitize("````\n```\n中のコード\n```\n````\n本文\n")
  end

  def test_sanitize_keeps_tag_line_and_details
    body = sanitized('2612/1209.md')

    assert_includes body, '#2026年12月 #December #水曜日'
    assert_includes body, ':::details 数え方の候補'
  end

  private

  def sanitized(relative_path)
    Dekita::Mikke::Collector.sanitize(File.read(File.join(FIXTURES, relative_path), encoding: 'UTF-8'))
  end

  def collect_dates(root, today:, period:)
    Dekita::Mikke::Collector.new(root:).collect(today:, period:).map(&:date)
  end

  def with_reports(*dates)
    Dir.mktmpdir do |root|
      dates.each do |date|
        dir = File.join(root, date.strftime('%y%m'))
        FileUtils.mkdir_p(dir)
        File.write(File.join(dir, date.strftime('%m%d.md')), "# やったこと（Y）\n")
      end
      yield root
    end
  end
end
