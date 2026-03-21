# claude-statusline

## 專案結構
- `src/install.js` — npm 安裝腳本，執行依賴檢查與設定 Claude Code settings
- `src/statusline.sh` — statusline 主腳本，透過 stdin 接收 JSON input

## 重要依賴
- Claude Code v2.1.80+ 必須（使用原生 `rate_limits` 欄位，不需 OAuth/curl）
- `jq`、`git`（安裝腳本會檢查）

## 發版流程
更新 `package.json` 版本號後：
```bash
git tag v<version>
git push origin v<version>
```
GitHub Actions 會自動 publish 到 npm（需 `NPM_TOKEN` secret）
