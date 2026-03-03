#!/usr/bin/env ruby
# format_questions.rb — 問題データ整形スクリプト
# テキスト形式の問題をJSON形式に変換する
# 使い方: ruby scripts/format_questions.rb input.txt output.json

require 'json'

# 問題JSONのスキーマ例
QUESTION_SCHEMA = {
  id: 'FE-A-001',           # 問題ID（試験種別-科目-連番）
  subject: 'A',              # A or B
  category: 'network',       # 分野
  difficulty: 2,             # 難易度 1-3
  question: '問題文...',
  choices: {
    a: '選択肢A',
    b: '選択肢B',
    c: '選択肢C',
    d: '選択肢D'
  },
  answer: 'a',
  explanation: '解説...',
  keywords: ['TCP', 'UDP'],
  memorized: false,          # 記憶定着フラグ
  last_answered: nil,        # 最終解答日
  correct_count: 0,          # 正解回数
  total_count: 0             # 解答回数
}.freeze

def print_schema
  puts '=== 問題JSONスキーマ ==='
  puts JSON.pretty_generate(QUESTION_SCHEMA)
end

def create_sample_json(output_path)
  sample = [
    QUESTION_SCHEMA.merge(
      id: 'FE-A-001',
      category: 'network',
      question: 'TCPとUDPの説明として適切なものはどれか。',
      choices: {
        a: 'TCPはコネクションレス型で高速な転送に向く',
        b: 'UDPは信頼性の高いデータ転送を保証する',
        c: 'TCPは3ウェイハンドシェイクで接続を確立する',
        d: 'UDPはフロー制御・輻輳制御を行う'
      },
      answer: 'c',
      explanation: 'TCPは3ウェイハンドシェイク（SYN→SYN-ACK→ACK）により接続を確立し、信頼性のある通信を実現する。',
      keywords: ['TCP', 'UDP', '3ウェイハンドシェイク']
    )
  ]

  File.write(output_path, JSON.pretty_generate(sample))
  puts "サンプル問題を #{output_path} に出力しました"
end

output_path = ARGV[0] || File.expand_path('../assets/questions/sample.json', __dir__)
print_schema
puts
create_sample_json(output_path)
