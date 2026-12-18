# frozen_string_literal: true

module Dekita
  # 日報から「過去の自分より成長した証拠」を見つけて言葉にする CLI
  module Mikke
  end
end

require_relative 'mikke/collector'
require_relative 'mikke/stats'
require_relative 'mikke/reviewer'
require_relative 'mikke/verifier'
require_relative 'mikke/cli'
