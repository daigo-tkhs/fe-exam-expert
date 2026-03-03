#!/usr/bin/env ruby
# calc_score.rb — スコア記録・集計スクリプト
# 使い方: ruby scripts/calc_score.rb

require 'csv'
require 'date'

SCORES_FILE = File.expand_path('../assets/scores/progress.csv', __dir__)
PASS_SCORE = 600
TARGET_SCORE = 700

def record_score
  print '試験種別 (例: mock_1, mock_2, official): '
  exam_type = gets.chomp

  print '科目A スコア (未受験なら空Enter): '
  subject_a = gets.chomp
  subject_a = subject_a.empty? ? nil : subject_a.to_i

  print '科目B スコア (未受験なら空Enter): '
  subject_b = gets.chomp
  subject_b = subject_b.empty? ? nil : subject_b.to_i

  print 'メモ: '
  memo = gets.chomp

  row = [Date.today.to_s, exam_type, subject_a, subject_b, memo]

  CSV.open(SCORES_FILE, 'a') do |csv|
    csv << row
  end

  puts "\n記録しました: #{row.join(', ')}"
  show_result(subject_a, subject_b)
end

def show_result(subject_a, subject_b)
  puts "\n--- 判定 ---"
  if subject_a
    status = subject_a >= TARGET_SCORE ? '目標達成!' : subject_a >= PASS_SCORE ? '合格圏' : '要強化'
    puts "科目A: #{subject_a}点 → #{status}"
  end
  if subject_b
    status = subject_b >= TARGET_SCORE ? '目標達成!' : subject_b >= PASS_SCORE ? '合格圏' : '要強化'
    puts "科目B: #{subject_b}点 → #{status}"
  end
end

def show_history
  puts "\n--- スコア履歴 ---"
  puts '%-12s %-10s %-8s %-8s %s' % %w[日付 種別 科目A 科目B メモ]
  puts '-' * 60

  CSV.foreach(SCORES_FILE, headers: true) do |row|
    next if row['date']&.start_with?('#')
    puts '%-12s %-10s %-8s %-8s %s' % [
      row['date'] || '',
      row['exam_type'] || '',
      row['subject_a'] || '-',
      row['subject_b'] || '-',
      row['memo'] || ''
    ]
  end
end

puts '=== FE試験 スコア管理 ==='
puts '1. スコアを記録する'
puts '2. 履歴を表示する'
print '選択 (1/2): '
choice = gets.chomp

case choice
when '1' then record_score
when '2' then show_history
else puts '1 か 2 を入力してください'
end
