#!/usr/bin/env ruby
# import_kakomon.rb — 過去問道場 CSV 解析・弱点自動更新スクリプト
#
# 使い方:
#   ruby scripts/import_kakomon.rb
#   ruby scripts/import_kakomon.rb assets/scores/kakomon_results.csv
#
# 期待するCSV列（fe-siken.com エクスポート形式）:
#   問題番号, 大分類, 中分類, 試験実施回, 正誤, 解答, 正解, 学習日時

require 'csv'
require 'date'

# ─── 設定 ──────────────────────────────────────────────────────────────────
ROOT_DIR         = File.expand_path('..', __dir__)
DEFAULT_CSV      = File.join(ROOT_DIR, 'assets/scores/kakomon_results.csv')
WEAK_POINTS_FILE = File.join(ROOT_DIR, 'references/weak-points.md')

WEAK_THRESHOLD     = 0.60  # 正解率60%未満 → 弱点認定
PRIORITY_THRESHOLD = 0.40  # 正解率40%未満 → 高優先度
MIN_ATTEMPTS       = 2     # 最低この回数以上解いた分野だけ評価対象にする

# ─── シラバスVer.9.x 新規・強化トピック定義 ──────────────────────────────
# キー = 中分類名（CSVと一致させる）、value = { version追加, 説明, 重要度 }
SYLLABUS_V9_TOPICS = {
  # AI・機械学習（Ver.9.0で大幅追加）
  'AI・機械学習'            => { ver: '9.0', desc: '生成AI・深層学習(CNN)・n-gram追加', priority: :high },
  'データサイエンス'         => { ver: '9.0', desc: 'データ収集・標準化・外れ値処理・移動平均追加', priority: :high },
  # UI/UX（Ver.9.0で新規追加）
  'ヒューマンインタフェース'  => { ver: '9.0', desc: '5段階UX設計モデル・レスポンシブWebデザイン追加', priority: :medium },
  # インフラ・DevOps
  'システム構成要素'         => { ver: '9.0', desc: 'IaC(Infrastructure as Code)・DevOps追加', priority: :medium },
  'ストレージ'               => { ver: '9.0', desc: 'RAID10追加', priority: :low },
  # データベース
  'データベース'             => { ver: '9.0', desc: 'NoSQL（ドキュメント指向・キーバリュー型）追加', priority: :medium },
  # セキュリティ
  'セキュリティ'             => { ver: '9.0', desc: 'WPA3・3-2-1ルール・AI活用セキュリティ追加', priority: :high },
  # ネットワーク
  'ネットワーク'             => { ver: '9.2', desc: '無線LAN新規格・クラウドネットワーク強化', priority: :medium },
  # ビジネス・法務
  '法務'                    => { ver: '9.2', desc: '中小受託取引適正化法（旧:下請法）に更新', priority: :low },
  'システム戦略'             => { ver: '9.0', desc: 'Webマーケティング・IT利活用動向追加', priority: :low },
  # プログラミング言語
  'アルゴリズムとプログラミング' => { ver: '9.0', desc: 'R・Julia・Go言語追加', priority: :medium },
}.freeze

# 大分類 → 科目マッピング
CATEGORY_TO_SUBJECT = {
  '基礎理論'         => '科目A（テクノロジ系）',
  'コンピュータシステム' => '科目A（テクノロジ系）',
  '技術要素'         => '科目A（テクノロジ系）',
  'システム開発技術'  => '科目A（テクノロジ系）',
  'マネジメント'     => '科目A（マネジメント系）',
  'ストラテジ'       => '科目A（ストラテジ系）',
}.freeze

# ─── データ構造 ─────────────────────────────────────────────────────────────
Result = Struct.new(:question_id, :major, :minor, :session, :correct, :answered, :answer, :date)

# ─── CSVパーサー ─────────────────────────────────────────────────────────────
class KakomonParser
  # fe-siken.com の列名バリエーションに対応
  COLUMN_ALIASES = {
    question_id: %w[問題番号 問題ID ID],
    major:       %w[大分類 カテゴリ],
    minor:       %w[中分類 サブカテゴリ 分野],
    session:     %w[試験実施回 年度 実施回],
    correct:     %w[正誤 結果 正否],
    answered:    %w[解答 あなたの解答 選択],
    answer:      %w[正解 正解選択肢],
    date:        %w[学習日時 解答日時 日時 日付],
  }.freeze

  def self.parse(path)
    raise "CSVファイルが見つかりません: #{path}" unless File.exist?(path)

    # BOM|UTF-8 は BOM なしファイルでも安全に動作する
    rows = CSV.read(path, headers: true, encoding: 'BOM|UTF-8')

    col_map = detect_columns(rows.headers)
    puts "  列マッピング: #{col_map.map { |k, v| "#{k}=#{v}" }.join(', ')}"

    rows.filter_map do |row|
      next if row.to_h.values.all?(&:nil?)  # 空行スキップ

      Result.new(
        row[col_map[:question_id]],
        row[col_map[:major]]&.strip,
        row[col_map[:minor]]&.strip,
        row[col_map[:session]],
        parse_correct(row[col_map[:correct]]),
        row[col_map[:answered]],
        row[col_map[:answer]],
        parse_date(row[col_map[:date]])
      )
    end
  end

  def self.detect_columns(headers)
    COLUMN_ALIASES.transform_values do |aliases|
      aliases.find { |a| headers.include?(a) }
    end
  end

  def self.parse_correct(val)
    return nil if val.nil?
    %w[○ 〇 1 true 正解 correct].include?(val.strip.downcase)
  end

  def self.parse_date(val)
    return nil if val.nil?
    Date.parse(val.strip)
  rescue ArgumentError, TypeError
    nil
  end
end

# ─── 分析エンジン ────────────────────────────────────────────────────────────
class Analyzer
  attr_reader :results, :by_minor, :by_major

  def initialize(results)
    @results  = results
    @by_minor = group_and_calc(results, :minor, :major)
    @by_major = group_and_calc(results, :major)
  end

  def weak_categories
    @by_minor
      .select { |_, s| s[:total] >= MIN_ATTEMPTS && s[:rate] < WEAK_THRESHOLD }
      .sort_by { |_, s| s[:rate] }
  end

  def summary
    total   = results.size
    correct = results.count(&:correct)
    {
      total:   total,
      correct: correct,
      rate:    total.zero? ? 0.0 : correct.fdiv(total),
      sessions: results.map(&:session).compact.uniq.sort,
      date_range: [results.map(&:date).compact.min, results.map(&:date).compact.max],
    }
  end

  private

  def group_and_calc(results, key, parent_key = nil)
    results
      .group_by(&key)
      .transform_values do |rows|
        total   = rows.size
        correct = rows.count(&:correct)
        rate    = total.zero? ? 0.0 : correct.fdiv(total)
        parent  = parent_key ? rows.first.public_send(parent_key) : nil
        { total: total, correct: correct, rate: rate, parent: parent }
      end
  end
end

# ─── 弱点MD生成 ──────────────────────────────────────────────────────────────
class WeakPointsWriter
  def initialize(analyzer)
    @analyzer = analyzer
  end

  def generate_section
    weaks   = @analyzer.weak_categories
    summary = @analyzer.summary

    lines = []
    lines << "## 過去問道場 解析結果（自動更新）"
    lines << ""
    lines << "最終解析日：#{Date.today}"
    lines << "解析対象：#{summary[:total]}問 ／ 正解率：#{format_rate(summary[:rate])} ／ " \
             "実施回：#{summary[:sessions].join('、')}"
    lines << ""

    if weaks.empty?
      lines << "> 弱点なし（全中分類で正解率60%以上）"
    else
      lines << "### 弱点中分類（正解率60%未満）"
      lines << ""
      lines << "| 優先度 | 中分類 | 大分類 | 正解率 | 回数 | Ver.9新項目 |"
      lines << "|--------|--------|--------|--------|------|-------------|"

      weaks.each do |minor, stat|
        priority  = priority_label(stat[:rate])
        major     = stat[:parent] || '不明'
        v9        = SYLLABUS_V9_TOPICS[minor]
        v9_mark   = v9 ? "★Ver.#{v9[:ver]}" : '-'
        lines << "| #{priority} | #{minor} | #{major} | #{format_rate(stat[:rate])} | #{stat[:total]}問 | #{v9_mark} |"
      end
    end

    lines << ""
    lines << "### Ver.9.x 新項目の正解率"
    lines << ""

    SYLLABUS_V9_TOPICS.each do |minor, meta|
      stat = @analyzer.by_minor[minor]
      if stat
        mark = stat[:rate] < WEAK_THRESHOLD ? '要強化' : '合格圏'
        lines << "- [#{stat[:rate] < WEAK_THRESHOLD ? ' ' : 'x'}] **#{minor}**（Ver.#{meta[:ver]}追加）" \
                 "：#{format_rate(stat[:rate])} [#{mark}] — #{meta[:desc]}"
      else
        lines << "- [ ] **#{minor}**（Ver.#{meta[:ver]}追加）：未演習 — #{meta[:desc]}"
      end
    end

    lines.join("\n")
  end

  def update_file!
    existing = File.exist?(WEAK_POINTS_FILE) ? File.read(WEAK_POINTS_FILE) : ""

    # 既存の「過去問道場 解析結果」セクションを置き換え、なければ末尾に追加
    marker_start = "## 過去問道場 解析結果（自動更新）"
    marker_end   = "\n## "

    new_section = generate_section

    if existing.include?(marker_start)
      start_pos = existing.index(marker_start)
      end_pos   = existing.index(marker_end, start_pos + marker_start.length)
      if end_pos
        updated = existing[0...start_pos] + new_section + "\n\n" + existing[end_pos..]
      else
        updated = existing[0...start_pos] + new_section
      end
    else
      # 初回追加：手動記録セクションを保持したまま末尾に追加
      updated = existing.rstrip + "\n\n---\n\n" + new_section
    end

    File.write(WEAK_POINTS_FILE, updated.rstrip + "\n")
    puts "  #{WEAK_POINTS_FILE} を更新しました"
  end

  private

  def format_rate(rate)
    "#{(rate * 100).round(1)}%"
  end

  def priority_label(rate)
    rate < PRIORITY_THRESHOLD ? '🔴 高' : '🟡 中'
  end
end

# ─── レポート表示 ────────────────────────────────────────────────────────────
def print_report(analyzer)
  s = analyzer.summary
  puts ""
  puts "━" * 55
  puts "  FE過去問 解析レポート"
  puts "━" * 55
  puts "  総問数：#{s[:total]}問　正解：#{s[:correct]}問　正解率：#{"%.1f" % (s[:rate] * 100)}%"
  puts "  期間：#{s[:date_range].map { |d| d&.to_s || '不明' }.join(' 〜 ')}"
  puts "  実施回：#{s[:sessions].join('、')}"
  puts ""

  puts "【大分類別 正解率】"
  analyzer.by_major
    .sort_by { |_, v| v[:rate] }
    .each do |major, stat|
      bar    = '█' * (stat[:rate] * 20).round + '░' * (20 - (stat[:rate] * 20).round)
      mark   = stat[:rate] < WEAK_THRESHOLD ? ' ← 要強化' : ''
      puts "  #{major.ljust(20)} #{bar} #{"%.1f" % (stat[:rate] * 100)}% (#{stat[:total]}問)#{mark}"
    end

  puts ""
  puts "【弱点中分類 TOP10（正解率昇順）】"
  weaks = analyzer.weak_categories.first(10)
  if weaks.empty?
    puts "  （弱点なし）"
  else
    weaks.each.with_index(1) do |(minor, stat), i|
      v9   = SYLLABUS_V9_TOPICS[minor]
      flag = v9 ? " ★Ver.#{v9[:ver]}新項目" : ""
      puts "  #{i.to_s.rjust(2)}. #{minor.ljust(22)} #{"%.1f" % (stat[:rate] * 100)}% (#{stat[:total]}問)#{flag}"
    end
  end

  puts ""
  puts "【シラバスVer.9.x 新項目 カバレッジ】"
  SYLLABUS_V9_TOPICS.each do |minor, meta|
    stat = analyzer.by_minor[minor]
    if stat
      icon = stat[:rate] < WEAK_THRESHOLD ? '✗' : '✓'
      puts "  [#{icon}] #{minor.ljust(22)} #{"%.1f" % (stat[:rate] * 100)}% (Ver.#{meta[:ver]})"
    else
      puts "  [?] #{minor.ljust(22)} 未演習 (Ver.#{meta[:ver]})"
    end
  end
  puts "━" * 55
end

# ─── エントリポイント ────────────────────────────────────────────────────────
csv_path = ARGV[0] || DEFAULT_CSV

puts "=== 過去問道場 CSV 解析スクリプト ==="
puts "CSVファイル: #{csv_path}"
puts ""

begin
  print "1. CSVを読み込み中..."
  results = KakomonParser.parse(csv_path)
  puts " #{results.size}件 読み込み完了"

  print "2. 分析中..."
  analyzer = Analyzer.new(results)
  puts " 完了（#{analyzer.by_minor.size}中分類）"

  print_report(analyzer)

  print "\nreferences/weak-points.md を自動更新しますか？ [Y/n]: "
  answer = $stdin.gets&.chomp || 'y'
  if answer.downcase != 'n'
    print "3. weak-points.md を更新中..."
    writer = WeakPointsWriter.new(analyzer)
    writer.update_file!
    puts "\n完了しました。"
  else
    puts "更新をスキップしました。"
  end

  print "4. summary.json を更新中..."
  require_relative 'build_summary'
  SummaryBuilder.build!

rescue => e
  puts "\nエラー: #{e.message}"
  puts e.backtrace.first(3).join("\n")
  exit 1
end
