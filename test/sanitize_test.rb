# frozen_string_literal: true

require 'test_helper'

# Collector.sanitize（AI に送らない部分の除外）のテスト
class SanitizeTest < Minitest::Test
  FIXTURES = File.expand_path('fixtures', __dir__)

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
end
