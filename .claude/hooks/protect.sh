#!/usr/bin/env bash
# PreToolUse フック：分担A（ユーザーが自分で書く）のファイルを AI が編集できないようにする。
# 終了コード 2 で終わると、Claude Code はツールの実行を中止し、標準エラーの内容を AI に伝える。
set -euo pipefail

input=$(cat)
tool_name=$(jq -r '.tool_name // empty' <<<"$input")

protected_paths=(
  "lib/dekita/mikke/verifier.rb"
  "test/verifier_test.rb"
)

block() {
  echo "$1 は分担A（ユーザーが自分で書くファイル）のため、AIによる編集は禁止されています。完成コードは出さず、ヒントやレビューで支援してください。" >&2
  exit 2
}

case "$tool_name" in
  Edit | Write | MultiEdit | NotebookEdit)
    file_path=$(jq -r '.tool_input.file_path // .tool_input.notebook_path // empty' <<<"$input")
    for path in "${protected_paths[@]}"; do
      if [[ "$file_path" == "$path" || "$file_path" == */"$path" ]]; then
        block "$path"
      fi
    done
    ;;
  Bash)
    command=$(jq -r '.tool_input.command // empty' <<<"$input")
    for path in "${protected_paths[@]}"; do
      name=$(basename "$path")
      if [[ "$command" == *"$name"* ]]; then
        block "$path"
      fi
    done
    ;;
esac

exit 0
