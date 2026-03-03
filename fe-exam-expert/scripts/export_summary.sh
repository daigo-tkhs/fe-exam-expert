#!/bin/bash
# export_summary.sh — 週次学習サマリー出力スクリプト
# 使い方: bash scripts/export_summary.sh

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"
DATE=$(date +%Y-%m-%d)
WEEK=$(date +%Y-W%V)

echo "=== FE試験 週次サマリー: ${WEEK} ==="
echo "出力日: ${DATE}"
echo

echo "--- スコア直近記録 ---"
if [ -f "${ROOT_DIR}/assets/scores/progress.csv" ]; then
  tail -5 "${ROOT_DIR}/assets/scores/progress.csv" | grep -v '^#'
else
  echo "スコアファイルが見つかりません"
fi

echo
echo "--- 弱点リスト（未解消） ---"
if [ -f "${ROOT_DIR}/references/weak-points.md" ]; then
  grep '^\- \[ \]' "${ROOT_DIR}/references/weak-points.md" | head -10
else
  echo "弱点ファイルが見つかりません"
fi

echo
echo "--- Roadmap チェックリスト（未完了） ---"
if [ -f "${ROOT_DIR}/Roadmap.md" ]; then
  grep '^\- \[ \]' "${ROOT_DIR}/Roadmap.md" | head -10
else
  echo "Roadmapファイルが見つかりません"
fi

echo
echo "サマリー完了。学習継続！"
