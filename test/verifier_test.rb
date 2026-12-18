# frozen_string_literal: true

require 'test_helper'

class VerifierTest < Minitest::Test
  def test_quoted_when_quote_is_in_report_of_date
    assert(Dekita::Mikke::Verifier.new.quoted?(reports, '2026-12-15', '15/20'))
  end

  def test_not_quoted_when_quote_is_in_report_of_another_date
    refute(Dekita::Mikke::Verifier.new.quoted?(reports, '2026-12-14', '15/20'))
  end

  def test_not_quoted_when_no_report_of_the_date
    refute(Dekita::Mikke::Verifier.new.quoted?(reports, '2026-12-16', '15/20'))
  end

  def test_not_quoted_when_quote_is_paraphrased
    refute(Dekita::Mikke::Verifier.new.quoted?(reports, '2026-12-15', '15/20まで解けました'))
  end

  def test_not_quoted_when_quote_is_empty
    refute(Dekita::Mikke::Verifier.new.quoted?(reports, '2026-12-15', ''))
  end

  def test_quoted_when_quote_has_surrounding_spaces
    assert(Dekita::Mikke::Verifier.new.quoted?(reports, '2026-12-15', " 15/20 \n"))
  end

  def test_not_quoted_when_quote_is_only_spaces
    refute(Dekita::Mikke::Verifier.new.quoted?(reports, '2026-12-15', '   '))
  end

  private

  def reports
    [Dekita::Mikke::Report.new(date: Date.new(2026, 12, 14), body: "8/20 だった\n"),
     Dekita::Mikke::Report.new(date: Date.new(2026, 12, 15), body: "15/20 まで解けた\n")]
  end
end
