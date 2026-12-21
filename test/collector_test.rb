# frozen_string_literal: true

require 'test_helper'
require 'tmpdir'
require 'fileutils'

class CollectorTest < Minitest::Test
  FIXTURES = File.expand_path('fixtures', __dir__)

  # --- test/fixtures を使うテスト ---

  def test_collects_reports_of_one_month_in_date_order
    reports = Dekita::Mikke::Collector.new(root: FIXTURES).collect(today: Date.new(2026, 12, 14))

    assert_equal([8, 9, 11, 12, 13, 14], reports.map { |r| r.date.day })
    refute(reports.any? { |r| r.date.month == 6 })
  end

  # --- 一時フォルダを使う、集める範囲のテスト ---

  def test_month_boundary_when_month_has_enough_reports
    dates = [d(2026, 11, 15), d(2026, 11, 16), d(2026, 11, 20), d(2026, 12, 1), d(2026, 12, 10), d(2026, 12, 15)]

    with_reports(*dates) do |root|
      assert_equal dates.drop(1), collect_dates(root, today: d(2026, 12, 15))
    end
  end

  def test_goes_back_when_month_has_fewer_than_five_reports
    dates = [d(2026, 1, 1), d(2026, 2, 5), d(2026, 3, 18), d(2026, 4, 2), d(2026, 5, 3)]

    with_reports(*dates) do |root|
      assert_equal dates, collect_dates(root, today: d(2026, 5, 3))
    end
  end

  def test_goes_back_only_to_five_reports_across_year_boundary
    dates = [d(2025, 10, 1), d(2025, 11, 1), d(2025, 12, 1), d(2025, 12, 27), d(2026, 1, 2), d(2026, 3, 1)]

    with_reports(*dates) do |root|
      assert_equal dates.drop(1), collect_dates(root, today: d(2026, 3, 1))
    end
  end

  def test_returns_all_reports_when_fewer_than_five_in_total
    with_reports(d(2026, 12, 1), d(2026, 12, 15)) do |root|
      assert_equal [d(2026, 12, 1), d(2026, 12, 15)], collect_dates(root, today: d(2026, 12, 15))
    end
  end

  def test_ignores_reports_after_today
    with_reports(d(2026, 12, 15), d(2026, 12, 16)) do |root|
      assert_equal [d(2026, 12, 15)], collect_dates(root, today: d(2026, 12, 15))
    end
  end

  def test_finds_reports_moved_into_subfolder
    with_reports(d(2026, 12, 15)) do |root|
      write_report(File.join(root, 'old'), d(2026, 9, 30))

      assert_equal [d(2026, 9, 30), d(2026, 12, 15)], collect_dates(root, today: d(2026, 12, 15))
    end
  end

  def test_ignores_files_that_are_not_reports
    with_reports(d(2026, 12, 15)) do |root|
      FileUtils.mkdir_p(File.join(root, '2612'))
      File.write(File.join(root, '2612', 'template.md'), "# やったこと（Y）\n")
      write_path(root, '2613/1301.md')
      write_path(root, '2612/1101.md')

      assert_equal [d(2026, 12, 15)], collect_dates(root, today: d(2026, 12, 31))
    end
  end

  def test_returns_empty_array_when_no_reports
    with_reports do |root|
      assert_empty collect_dates(root, today: d(2026, 12, 15))
    end
  end

  def test_raises_when_root_does_not_exist
    assert_raises(ArgumentError) { Dekita::Mikke::Collector.new(root: File.join(FIXTURES, 'no_such_dir')) }
  end

  private

  def d(year, month, day)
    Date.new(year, month, day)
  end

  def collect_dates(root, today:)
    Dekita::Mikke::Collector.new(root:).collect(today:).map(&:date)
  end

  def with_reports(*dates)
    Dir.mktmpdir do |root|
      dates.each { |date| write_report(root, date) }
      yield root
    end
  end

  def write_report(root, date)
    write_path(root, date.strftime('%y%m/%m%d.md'))
  end

  def write_path(root, relative)
    path = File.join(root, relative)
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, "# やったこと（Y）\n")
  end
end
