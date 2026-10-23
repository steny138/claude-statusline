# claude-statusline

## 專案結構
- `src/install.js` — npm 安裝腳本，執行依賴檢查與設定 Claude Code settings
- `src/statusline.sh` — statusline 主腳本，透過 stdin 接收 JSON input

## 重要依賴
- Claude Code v2.1.80+ 必須（使用原生 `rate_limits` 欄位，不需 OAuth/curl）
- prompt cache 狀態用 v2.1.251+ 的 `prompt_cache` 欄位；舊版無此欄位時不顯示。jq 判斷 `warm` 不可用 `// empty`（會把 `false` 吞掉）
- `jq`、`git`（安裝腳本會檢查）

## 發版流程
更新 `package.json` 版本號後：
```bash
git tag v<version>
git push origin v<version>
```
GitHub Actions 會自動 publish 到 npm（需 `NPM_TOKEN` secret）
