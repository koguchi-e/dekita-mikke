# frozen_string_literal: true

require 'test_helper'

class MikkeTest < Minitest::Test
  def test_module_is_loaded
    assert_kind_of Module, Dekita::Mikke
  end
end
