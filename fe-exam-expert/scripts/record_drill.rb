#!/usr/bin/env ruby
# frozen_string_literal: true

# record_drill.rb — ドリル回答結果の記録スクリプト
#
# 使い方:
#   ruby scripts/record_drill.rb
#
# today_drill.json の各問について正誤とかかった秒数を入力し、
# assets/scores/drill_history.csv に追記する。

require 'json'
require 'csv'
require 'date'

BASE_DIR     = File.expand_path('..', __dir__)
DRILL_PATH   = File.join(BASE_DIR, 'assets', 'scores', 'today_drill.json')
HISTORY_PATH = File.join(BASE_DIR, 'assets', 'scores', 'drill_history.csv')
CSV_HEADERS  = %w[date theme type correct seconds].freeze

def load_drill
  raise "ドリルファイルが見つかりません。先に generate_drill.rb を実行してください。\n  => #{DRILL_PATH}" unless File.exist?(DRILL_PATH)
  data = JSON.parse(File.read(DRILL_PATH))
  questions = data['drill'] || []
  raise 'ドリルに問題がありません。generate_drill.rb を再実行してください。' if questions.empty?
  [data, questions]
end

def ensure_csv_header
  return if File.exist?(HISTORY_PATH) && !File.zero?(HISTORY_PATH)
  CSV.open(HISTORY_PATH, 'w') { |csv| csv << CSV_HEADERS }
end

def ask_correct(category)
  loop do
    print "  正解しましたか？ [y/n]: "
    input = $stdin.gets&.chomp&.downcase
    return input == 'y' if %w[y n].include?(input)
    puts "  y か n を入力してください。"
  end
end

def ask_seconds(category)
  loop do
    print "  かかった秒数: "
    input = $stdin.gets&.chomp
    seconds = Integer(input, 10) rescue nil
    return seconds if seconds && seconds >= 0
    puts "  0以上の整数を入力してください。"
  end
end

def append_result(date, theme, type, correct, seconds)
  CSV.open(HISTORY_PATH, 'a') do |csv|
    csv << [date, theme, type, correct ? '○' : '×', seconds]
  end
end

# ----------------------------------------------------------------
# メイン
# ----------------------------------------------------------------
data, questions = load_drill
ensure_csv_header

today         = Date.today.to_s
generated_at  = data['generated_at']

puts "=" * 60
puts " ドリル回答記録  #{today}"
puts " 生成日時: #{generated_at}"
puts "=" * 60

results = []

questions.each_with_index do |q, i|
  category = q['category']
  type     = q['type']
  note     = q['note']

  puts "\n問 #{i + 1}/#{questions.size}  [#{type}]"
  puts "  テーマ : #{category}"
  puts "  補足   : #{note}"

  correct = ask_correct(category)
  seconds = ask_seconds(category)

  append_result(today, category, type, correct, seconds)
  results << { category: category, correct: correct, seconds: seconds }

  puts "  => #{correct ? '正解 ○' : '不正解 ×'}  #{seconds}秒  記録しました。"
end

# ----------------------------------------------------------------
# セッションサマリー
# ----------------------------------------------------------------
puts "\n" + "=" * 60
puts " セッションサマリー"
puts "=" * 60
correct_count = results.count { |r| r[:correct] }
total         = results.size
total_seconds = results.sum { |r| r[:seconds] }

puts "  正解数  : #{correct_count} / #{total}"
puts "  合計時間: #{total_seconds}秒（平均 #{total.zero? ? 0 : (total_seconds.to_f / total).round(1)}秒/問）"
puts ""
results.each do |r|
  mark = r[:correct] ? '○' : '×'
  puts "  #{mark} #{r[:category]}  #{r[:seconds]}秒"
end
puts "\n=> #{HISTORY_PATH} に保存しました。"
