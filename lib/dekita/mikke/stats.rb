# frozen_string_literal: true

module Dekita
  module Mikke
    Stats = Data.define(:days, :done_tasks)

    # 日報から数えた数値。AI に渡す材料にだけ使い、そのまま表示しない
    #   days       日報を書いた日数
    #   done_tasks - [x] の件数
    class Stats
      DONE_TASK = /\A\s*- \[x\] /

      # reports は Collector#collect が返す Report の配列
      def self.from(reports)
        new(
          days: reports.size,
          done_tasks: reports.sum { |report| count_done_tasks(report.body) }
        )
      end

      def self.count_done_tasks(body)
        body.each_line.count { |line| line.match?(DONE_TASK) }
      end
      private_class_method :count_done_tasks
    end
  end
end
