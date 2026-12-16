# frozen_string_literal: true

require 'test_helper'

class StatsTest < Minitest::Test
  FIXTURES = File.expand_path('fixtures', __dir__)

  def test_counts_days_for_one_week
    reports = Dekita::Mikke::Collector.new(root: FIXTURES).collect(today: Date.new(2026, 12, 14), period: :week)

    assert_equal 6, Dekita::Mikke::Stats.from(reports).days
  end

  def test_all_zero_when_no_reports
    assert_equal Dekita::Mikke::Stats.new(days: 0, done_tasks: 0), Dekita::Mikke::Stats.from([])
  end

  def test_counts_nested_done_tasks_and_ignores_unchecked
    body = <<~MD
      - [x] 開発
        - [x] テストを書く
        - [ ] リファクタリング
      - [ ] 復習
    MD

    assert_equal 2, Dekita::Mikke::Stats.from([report(body)]).done_tasks
  end

  def test_sums_done_tasks_across_reports
    reports = [report("- [x] 開発\n"), report("- [x] 読書\n- [x] 復習\n")]

    assert_equal 3, Dekita::Mikke::Stats.from(reports).done_tasks
  end

  private

  def report(body)
    Dekita::Mikke::Report.new(date: Date.new(2026, 12, 14), body:)
  end
end
