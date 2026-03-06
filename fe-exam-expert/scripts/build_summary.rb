#!/usr/bin/env ruby
# frozen_string_literal: true

# build_summary.rb — 進捗サマリー生成モジュール
#
# import_kakomon.rb と generate_drill.rb から require_relative で呼び出される。
# 単体実行も可能: ruby scripts/build_summary.rb

require 'csv'
require 'json'
require 'date'

module SummaryBuilder
  BASE_DIR      = File.expand_path('..', __dir__)
  DRILL_HISTORY = File.join(BASE_DIR, 'assets/scores/drill_history.csv')
  PROGRESS_CSV  = File.join(BASE_DIR, 'assets/scores/progress.csv')
  WEAK_POINTS   = File.join(BASE_DIR, 'references/weak-points.md')
  OUTPUT_PATH   = File.join(BASE_DIR, 'assets/scores/summary.json')

  RECENT_DAYS = 7  # 直近セッション表示日数

  def self.build!
    summary = {
      generated_at:    Time.now.strftime('%Y-%m-%d %H:%M'),
      drill_by_theme:  drill_by_theme,
      recent_sessions: recent_sessions,
      weak_categories: weak_categories,
      score_history:   score_history
    }
    File.write(OUTPUT_PATH, JSON.pretty_generate(summary))
    puts "  summary.json を更新しました。"
    summary
  end

  # ── ドリル履歴から分野別正解率・平均秒数を集計 ──────────────────────────
  def self.drill_by_theme
    return {} unless readable?(DRILL_HISTORY)

    totals = Hash.new { |h, k| h[k] = { attempts: 0, correct: 0, total_seconds: 0 } }

    CSV.foreach(DRILL_HISTORY, headers: true, encoding: 'BOM|UTF-8') do |row|
      theme = row['theme']
      next if theme.nil?
      totals[theme][:attempts]      += 1
      totals[theme][:correct]       += 1 if row['correct'] == '○'
      totals[theme][:total_seconds] += row['seconds'].to_i
    end

    totals.transform_values do |s|
      {
        attempts:     s[:attempts],
        correct:      s[:correct],
        correct_rate: rate(s[:correct], s[:attempts]),
        avg_seconds:  s[:attempts].zero? ? nil : (s[:total_seconds].to_f / s[:attempts]).round(1)
      }
    end
  end

  # ── 直近 RECENT_DAYS 日分のセッションサマリー ────────────────────────────
  def self.recent_sessions
    return [] unless readable?(DRILL_HISTORY)

    by_date = Hash.new { |h, k| h[k] = { total: 0, correct: 0, total_seconds: 0 } }

    CSV.foreach(DRILL_HISTORY, headers: true, encoding: 'BOM|UTF-8') do |row|
      date = row['date']
      next if date.nil?
      by_date[date][:total]         += 1
      by_date[date][:correct]       += 1 if row['correct'] == '○'
      by_date[date][:total_seconds] += row['seconds'].to_i
    end

    by_date.sort_by { |date, _| date }.last(RECENT_DAYS).map do |date, s|
      {
        date:          date,
        total:         s[:total],
        correct:       s[:correct],
        correct_rate:  rate(s[:correct], s[:total]),
        total_seconds: s[:total_seconds]
      }
    end
  end

  # ── weak-points.md の弱点テーブルを読み込む ─────────────────────────────
  def self.weak_categories
    return [] unless File.exist?(WEAK_POINTS)

    raw = File.read(WEAK_POINTS)
    rows = raw.scan(
      /^\|\s*(🔴[^|]*|🟡[^|]*)\|\s*([^|]+)\|\s*([^|]+)\|\s*([\d.]+)%\s*\|\s*(\d+)問\s*\|\s*([^|]*)\|/
    )

    rows.map do |priority_icon, category, large_cat, rate_str, count_str, ver_flag|
      {
        priority:        priority_icon.strip.start_with?('🔴') ? 'high' : 'medium',
        category:        category.strip,
        large_cat:       large_cat.strip,
        correct_rate:    rate_str.strip.to_f / 100,
        attempts:        count_str.strip.to_i,
        is_new_syllabus: ver_flag.strip.start_with?('★')
      }
    end
  end

  # ── progress.csv のスコア履歴を読み込む ──────────────────────────────────
  def self.score_history
    return [] unless File.exist?(PROGRESS_CSV)

    rows = []
    CSV.foreach(PROGRESS_CSV, headers: true, encoding: 'BOM|UTF-8') do |row|
      next if row['date'].nil? || row['date'].start_with?('#')
      rows << {
        date:      row['date'],
        exam_type: row['exam_type'],
        subject_a: row['subject_a']&.to_i,
        subject_b: row['subject_b']&.to_i,
        memo:      row['memo']
      }
    end
    rows
  end

  # ── プライベートヘルパー ─────────────────────────────────────────────────
  def self.rate(correct, total)
    total.zero? ? nil : (correct.to_f / total).round(3)
  end
  private_class_method :rate

  def self.readable?(path)
    File.exist?(path) && !File.zero?(path)
  end
  private_class_method :readable?
end

# 単体実行時のみ build! を呼ぶ
SummaryBuilder.build! if __FILE__ == $PROGRAM_NAME
