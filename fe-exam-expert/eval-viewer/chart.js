// FE試験 スコア可視化スクリプト
// assets/scores/progress.csv を読み込んでグラフ描画する（将来実装）

// TODO: Chart.js または素のCanvas APIでスコア推移グラフを描画
// データソース: ../assets/scores/progress.csv

console.log('FE試験 進捗ダッシュボード - chart.js loaded');
console.log('スコアデータ: assets/scores/progress.csv を参照');

// サンプル描画（実データ読み込み後に置き換える）
const canvas = document.getElementById('scoreChart');
if (canvas) {
  const ctx = canvas.getContext('2d');
  canvas.width = 700;
  canvas.height = 200;
  ctx.fillStyle = '#eee';
  ctx.fillRect(0, 0, 700, 200);
  ctx.fillStyle = '#999';
  ctx.font = '16px sans-serif';
  ctx.textAlign = 'center';
  ctx.fillText('スコアデータを記録するとグラフが表示されます', 350, 100);
  // 合格ライン
  // 合格ライン: 600/1000 = 60% → 上から40% → y = 200 * 0.4 = 80
  const passY = canvas.height * (1 - 600 / 1000);
  ctx.strokeStyle = '#e74c3c';
  ctx.setLineDash([5, 5]);
  ctx.beginPath();
  ctx.moveTo(0, passY);
  ctx.lineTo(700, passY);
  ctx.stroke();
  ctx.fillStyle = '#e74c3c';
  ctx.font = '12px sans-serif';
  ctx.textAlign = 'left';
  ctx.fillText('合格ライン (600点)', 10, passY - 5);
}
