#!/usr/bin/env ruby
# frozen_string_literal: true

# generate_drill.rb
# weak-points.md と user_settings.json を読み込み、今日の3問をピックアップする。
# 使い方: ruby scripts/generate_drill.rb

require 'json'
require 'date'

BASE_DIR  = File.expand_path('..', __dir__)
SETTINGS_PATH    = File.join(BASE_DIR, 'config', 'user_settings.json')
WEAK_POINTS_PATH = File.join(BASE_DIR, 'references', 'weak-points.md')
OUTPUT_PATH      = File.join(BASE_DIR, 'assets', 'scores', 'today_drill.json')

# ----------------------------------------------------------------
# 設定ロード
# ----------------------------------------------------------------
settings = JSON.parse(File.read(SETTINGS_PATH))
check_in_time      = settings['check_in_time']       # "HH:MM"
difficulty_mode    = settings['difficulty_mode']      # "Standard" | "Hard"
focus_new_syllabus = settings['focus_on_new_syllabus'] # true | false

puts "=" * 60
puts " 今日のドリル生成"
puts " #{Date.today}  check-in: #{check_in_time}  mode: #{difficulty_mode}"
puts "=" * 60

# ----------------------------------------------------------------
# weak-points.md 解析
# ----------------------------------------------------------------
raw = File.read(WEAK_POINTS_PATH)

# 弱点テーブル行を抽出（| 優先度 | 中分類 | ... 形式）
table_rows = raw.scan(/^\|\s*(🔴[^|]*|🟡[^|]*)\|\s*([^|]+)\|\s*([^|]+)\|\s*([\d.]+)%\s*\|\s*(\d+問)\s*\|\s*([^|]*)\|/)

topics = table_rows.map do |priority_icon, category, large_cat, rate_str, count_str, ver_flag|
  rate  = rate_str.strip.to_f
  count = count_str.strip.to_i
  {
    priority:     priority_icon.strip.start_with?('🔴') ? 'high' : 'medium',
    category:     category.strip,
    large_cat:    large_cat.strip,
    correct_rate: rate,
    count:        count,
    is_new_syllabus: ver_flag.strip.start_with?('★'),
    ver_tag:      ver_flag.strip
  }
end

# Ver.9.x 新項目（未演習含む）を追加
new_syllabus_items = raw.scan(/^- \[[ x]\] \*\*([^\*]+)\*\*（([^）]+)）：([^\n—]+)/)
new_topics = new_syllabus_items.map do |name, ver, status_str|
  rate = status_str =~ /(\d+\.\d+)%/ ? $1.to_f : nil
  {
    priority:        'high',
    category:        name.strip,
    large_cat:       '新シラバス',
    correct_rate:    rate,
    count:           0,
    is_new_syllabus: true,
    ver_tag:         ver.strip,
    status:          status_str.strip
  }
end

# ----------------------------------------------------------------
# ドリル選定ロジック
# ----------------------------------------------------------------
drill = []

# --- 難問（Hardモード） ---
if difficulty_mode == 'Hard'
  # 計算・アルゴリズム系、または正解率30%以下を「悶絶級」と定義
  hard_candidates = topics.select do |t|
    t[:correct_rate] <= 30.0 ||
      t[:category].include?('アルゴリズム') ||
      t[:category].include?('計算') ||
      t[:category].include?('メモリ')
  end
  hard_candidates.sort_by! { |t| t[:correct_rate] || 0 }
  if (hard_pick = hard_candidates.first)
    drill << {
      type:     '今日の難問',
      category: hard_pick[:category],
      large_cat: hard_pick[:large_cat],
      correct_rate: hard_pick[:correct_rate],
      ver_tag:  hard_pick[:ver_tag],
      note:     "正解率 #{hard_pick[:correct_rate]}% — 悶絶級チャレンジ"
    }
  end
end

# --- Ver.9.x 新項目から1問（focus_on_new_syllabus が true のとき優先） ---
if focus_new_syllabus
  new_candidate = new_topics
    .select { |t| t[:correct_rate].nil? || t[:correct_rate] < 60 }
    .sort_by { |t| t[:correct_rate] || -1 }
    .first
  if new_candidate && drill.none? { |d| d[:category] == new_candidate[:category] }
    drill << {
      type:     'Ver.9.x 新項目',
      category: new_candidate[:category],
      large_cat: new_candidate[:large_cat],
      correct_rate: new_candidate[:correct_rate],
      ver_tag:  new_candidate[:ver_tag],
      note:     new_candidate[:status]
    }
  end
end

# --- 残枠を高優先度弱点で埋める（計3問） ---
remaining_slots = 3 - drill.size
high_priority = topics
  .select { |t| t[:priority] == 'high' }
  .reject { |t| drill.any? { |d| d[:category] == t[:category] } }
  .sort_by { |t| t[:correct_rate] }

high_priority.first(remaining_slots).each do |t|
  drill << {
    type:     '弱点強化',
    category: t[:category],
    large_cat: t[:large_cat],
    correct_rate: t[:correct_rate],
    ver_tag:  t[:ver_tag],
    note:     "正解率 #{t[:correct_rate]}%（#{t[:count]}問実施済）"
  }
end

# 3問に満たない場合は中優先度で補完
if drill.size < 3
  medium_priority = topics
    .select { |t| t[:priority] == 'medium' }
    .reject { |t| drill.any? { |d| d[:category] == t[:category] } }
    .sort_by { |t| t[:correct_rate] }

  medium_priority.first(3 - drill.size).each do |t|
    drill << {
      type:     '弱点強化',
      category: t[:category],
      large_cat: t[:large_cat],
      correct_rate: t[:correct_rate],
      ver_tag:  t[:ver_tag],
      note:     "正解率 #{t[:correct_rate]}%（#{t[:count]}問実施済）"
    }
  end
end

# ----------------------------------------------------------------
# 出力
# ----------------------------------------------------------------
output = {
  generated_at:   Time.now.strftime('%Y-%m-%d %H:%M'),
  check_in_time:  check_in_time,
  difficulty_mode: difficulty_mode,
  focus_new_syllabus: focus_new_syllabus,
  drill: drill
}

File.write(OUTPUT_PATH, JSON.pretty_generate(output))

puts "\n今日の3問:"
drill.each_with_index do |q, i|
  rate_label = q[:correct_rate] ? "#{q[:correct_rate]}%" : '未演習'
  puts "  #{i + 1}. [#{q[:type]}] #{q[:category]}（正解率: #{rate_label}）#{q[:ver_tag].empty? ? '' : " #{q[:ver_tag]}"}"
  puts "     #{q[:note]}"
end

puts "\n=> #{OUTPUT_PATH} に保存しました。"
