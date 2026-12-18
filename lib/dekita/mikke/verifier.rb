# frozen_string_literal: true

require 'date'

module Dekita
  module Mikke
    # AIの出力した引用が、同じ日の日報に書かれているかを確認する
    class Verifier
      def quoted?(reports, date, quote)
        quote = quote.strip
        return false if quote.empty?

        report = reports.find { |r| r.date.to_s == date }
        return false if report.nil?

        report.body.include?(quote)
      end

      def split_verified(reports, items)
        items.partition { |item| quoted?(reports, item['date'], item['quote']) }
      end

      def growth_verified?(reports, item)
        quoted?(reports, item['before']['date'], item['before']['quote']) &&
          quoted?(reports, item['after']['date'], item['after']['quote']) &&
          item['before']['date'] < item['after']['date']
      end

      def split_verified_growth(reports, items)
        items.partition { |item| growth_verified?(reports, item) }
      end
    end
  end
end
