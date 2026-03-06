#!/usr/bin/env ruby
# frozen_string_literal: true

# generate_drill.rb
# weak-points.md と user_settings.json を読み込み、今日の3問をピックアップする。
# 使い方: ruby scripts/generate_drill.rb

require 'json'
require 'date'

BASE_DIR         = File.expand_path('..', __dir__)
SETTINGS_PATH    = File.join(BASE_DIR, 'config', 'user_settings.json')
WEAK_POINTS_PATH = File.join(BASE_DIR, 'references', 'weak-points.md')
OUTPUT_PATH      = File.join(BASE_DIR, 'assets', 'scores', 'today_drill.json')

DRILL_SIZE             = 3
HARD_RATE_THRESHOLD    = 30.0
NEW_SYLLABUS_THRESHOLD = 60.0
HARD_KEYWORDS          = %w[アルゴリズム 計算 メモリ].freeze

# ----------------------------------------------------------------
# 設定ロード
# ----------------------------------------------------------------
raise "設定ファイルが見つかりません: #{SETTINGS_PATH}" unless File.exist?(SETTINGS_PATH)
raise "弱点ファイルが見つかりません: #{WEAK_POINTS_PATH}" unless File.exist?(WEAK_POINTS_PATH)

settings           = JSON.parse(File.read(SETTINGS_PATH))
check_in_time      = settings['check_in_time']
difficulty_mode    = settings['difficulty_mode']
focus_new_syllabus = settings['focus_on_new_syllabus']

puts "=" * 60
puts " 今日のドリル生成"
puts " #{Date.today}  check-in: #{check_in_time}  mode: #{difficulty_mode}"
puts "=" * 60

# ----------------------------------------------------------------
# weak-points.md 解析
# ----------------------------------------------------------------
raw = File.read(WEAK_POINTS_PATH)

# 弱点テーブル行を抽出（| 優先度 | 中分類 | ... 形式）
table_rows = raw.scan(
  /^\|\s*(🔴[^|]*|🟡[^|]*)\|\s*([^|]+)\|\s*([^|]+)\|\s*([\d.]+)%\s*\|\s*(\d+)問\s*\|\s*([^|]*)\|/
)

topics = table_rows.map do |priority_icon, category, large_cat, rate_str, count_str, ver_flag|
  {
    priority:        priority_icon.strip.start_with?('🔴') ? 'high' : 'medium',
    category:        category.strip,
    large_cat:       large_cat.strip,
    correct_rate:    rate_str.strip.to_f,
    count:           count_str.strip.to_i,
    is_new_syllabus: ver_flag.strip.start_with?('★'),
    ver_tag:         ver_flag.strip
  }
end

# Ver.9.x 新項目（未演習含む）を追加
new_syllabus_items = raw.scan(/^- \[[ x]\] \*\*([^\*]+)\*\*（([^）]+)）：([^\n—]+)/)
new_topics = new_syllabus_items.map do |name, ver, status_str|
  rate_match = status_str.match(/(\d+\.\d+)%/)
  {
    priority:        'high',
    category:        name.strip,
    large_cat:       '新シラバス',
    correct_rate:    rate_match ? rate_match[1].to_f : nil,
    count:           0,
    is_new_syllabus: true,
    ver_tag:         ver.strip,
    status:          status_str.strip
  }
end

# ----------------------------------------------------------------
# ヘルパー
# ----------------------------------------------------------------
def build_drill_item(type, topic, note)
  {
    type:         type,
    category:     topic[:category],
    large_cat:    topic[:large_cat],
    correct_rate: topic[:correct_rate],
    ver_tag:      topic[:ver_tag],
    note:         note
  }
end

def already_picked?(drill, category)
  drill.any? { |d| d[:category] == category }
end

# ----------------------------------------------------------------
# ドリル選定ロジック
# ----------------------------------------------------------------
drill = []

# --- 難問（Hardモード） ---
if difficulty_mode == 'Hard'
  hard_candidates = topics
    .select { |t| t[:correct_rate] <= HARD_RATE_THRESHOLD || HARD_KEYWORDS.any? { |kw| t[:category].include?(kw) } }
    .sort_by { |t| t[:correct_rate] }
  if (pick = hard_candidates.first)
    drill << build_drill_item('今日の難問', pick, "正解率 #{pick[:correct_rate]}% — 悶絶級チャレンジ")
  end
end

# --- Ver.9.x 新項目から1問（focus_on_new_syllabus が true のとき優先） ---
if focus_new_syllabus
  new_candidate = new_topics
    .select { |t| t[:correct_rate].nil? || t[:correct_rate] < NEW_SYLLABUS_THRESHOLD }
    .sort_by { |t| t[:correct_rate] || -1 }
    .first
  if new_candidate && !already_picked?(drill, new_candidate[:category])
    drill << build_drill_item('Ver.9.x 新項目', new_candidate, new_candidate[:status])
  end
end

# --- 残枠を高優先度弱点 → 中優先度弱点の順で埋める ---
%w[high medium].each do |priority|
  break if drill.size >= DRILL_SIZE
  candidates = topics
    .select { |t| t[:priority] == priority && !already_picked?(drill, t[:category]) }
    .sort_by { |t| t[:correct_rate] }
  candidates.first(DRILL_SIZE - drill.size).each do |t|
    drill << build_drill_item('弱点強化', t, "正解率 #{t[:correct_rate]}%（#{t[:count]}問実施済）")
  end
end

# ----------------------------------------------------------------
# 出力
# ----------------------------------------------------------------
output = {
  generated_at:       Time.now.strftime('%Y-%m-%d %H:%M'),
  check_in_time:      check_in_time,
  difficulty_mode:    difficulty_mode,
  focus_new_syllabus: focus_new_syllabus,
  drill:              drill
}

File.write(OUTPUT_PATH, JSON.pretty_generate(output))

puts "\n今日の3問:"
drill.each_with_index do |q, i|
  rate_label = q[:correct_rate] ? "#{q[:correct_rate]}%" : '未演習'
  ver_label  = (q[:ver_tag] && !q[:ver_tag].empty? && q[:ver_tag] != '-') ? " #{q[:ver_tag]}" : ''
  puts "  #{i + 1}. [#{q[:type]}] #{q[:category]}（正解率: #{rate_label}）#{ver_label}"
  puts "     #{q[:note]}"
end

puts "\n=> #{OUTPUT_PATH} に保存しました。"

require_relative 'build_summary'
SummaryBuilder.build!
