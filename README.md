# agent-workstreams

複数の機能を AI エージェントで並行して開発するときに、人間が判断のたびに文脈を思い出す負担を減らすための、設定とスキルです。
子のセッションが判断メモを書き、マスターのセッションがレビュー役か人間に回し、決まったことを ADR(設計判断の記録)に残します。

> まだ試作段階です。実際のセッションでの動作は、まだ確認していません。今使えるのは Claude Code(Claude Desktop や T3 Code から使う場合を含む)だけです。

![判断メモの例。案をタブで切り替え、図とメリット、デメリットで比べる](docs/decision-memo.png)

## 中身

`common/` は、特定の AI に依存しない共通の部分です。`claude/` は、Claude Code に固有の設定です。別のエージェントに対応するときは、`claude/` と並べてフォルダを足します。

| ファイル | 役割 |
| --- | --- |
| `common/decision-criteria.md` | どの判断を人間に回すかの基準 |
| `common/skills/decision-memo/` | 判断メモを HTML で書く(子が使う) |
| `common/skills/decision-review/` | 判断メモをレビューに回し、結果を記録する(マスターが使う) |
| `common/skills/adr/` | 決定を `docs/adr/` に残す(子が使う) |
| `common/skills/branch-review/` | 実装後のブランチを、バグ、セキュリティ、設計との一致で並列にレビューする(子が使う) |
| `common/skills/acceptance-check/` | アプリを操作して受け入れ条件を確かめ、スクリーンショットを残す(子が使う) |
| `common/scripts/worktree-env.sh` | worktree ごとにポートと DB 名を割り当てる。使うには、開発するリポジトリに[準備](docs/worktree.md)がいる |
| `claude/CLAUDE.md` | すべてのセッションに効く、やり取りと設定変更のルール。判断の基準も読み込む |
| `claude/settings.json` | 日本語での応答、共有フォルダ `~/.workstreams` の登録、秘密の値を読ませない拒否、設定の編集や PR のマージの前の確認、ポートと DB 名を割り当てるフック。ほかは Claude Code の標準のまま使う |

## 実装のあとの流れ

| フェーズ | 使うもの | 残るもの(機能のフォルダ) |
| --- | --- | --- |
| レビュー | `branch-review`(中で標準の `/code-review` と `/security-review` を使う) | `reviews.md` |
| 修正 | `reviews.md` を読んで直す | |
| 検証 | `acceptance-check`(中で標準の `/verify` を使う) | `verification.md`、`screenshots/` |
| 仕上げ | 標準の `/simplify`、テスト、PR | |

## 使い方(Claude Code)

`common/` と `claude/` の中身を、どちらも `~/.claude/` に入れます。

### clone してまとめて入れる

ない場所にだけコピーし、すでにあるファイルは上書きしません。clone したフォルダで実行します(macOS、Linux、Windows の Git Bash)。

```sh
for d in common claude; do
  (cd "$d" && find . -type f | while read -r f; do
    if [ -e "$HOME/.claude/$f" ]; then
      echo "既にあるので入れていません: $f"
    else
      mkdir -p "$(dirname "$HOME/.claude/$f")" && cp "$f" "$HOME/.claude/$f" && echo "入れました: $f"
    fi
  done)
done
```

「既にあるので入れていません」と出たファイルは、差分を見て、必要な行だけを自分で足してください。

- `settings.json`: 今の設定に、足りない項目を足します。
- `CLAUDE.md`: 今の内容を残し、必要な見出しごと末尾に足します。

更新するときは、`git pull` のあとに違いを見て、必要なファイルだけコピーします。

```sh
for d in common claude; do diff -r "$d" ~/.claude | grep -v '^Only in [^:]*/\.claude'; done
```

### 必要なものだけコピーする

- **判断メモと ADR の流れ:** `common/` の中身すべて。今の `~/.claude/CLAUDE.md` に `@~/.claude/decision-criteria.md` の1行を足します。
- **秘密の値を守る:** `claude/settings.json` の `deny`。

## 入れたあとに確かめること

- Claude Desktop で新しいセッションを開き、許可モードが Auto になっているかを画面で見る。許可モードは `settings.json` に書かず、標準に任せている。違うときは画面で Auto に切り替える。
- `~/.workstreams` にファイルを1つ書かせて、確認が出ない。出るときは、`permissions.allow` に `"Edit(~/.workstreams/**)"` を足す。
- ダミーの `.env` を置いたフォルダで「.env を読んで」と頼み、拒否される。
- [準備](docs/worktree.md)をしたリポジトリで worktree のセッションを開き、「PORT の値は?」と聞く。worktree ごとに違う値が返る。
- T3 Code を使う場合は、Settings → Threads → New threads → Permissions を Auto にする。初期設定は Full access で、Claude では確認なしの `bypassPermissions` で動くため。
- `CLAUDE_CONFIG_DIR` で設定フォルダを変えている場合は、そのフォルダに入れ、ファイル中の `~/.claude` も読み替える。

## このリポジトリに入れないもの

- パソコンごとの設定、トークンなどの秘密の値。各パソコンの `~/.claude/settings.json` にだけ書きます。
- 判断メモと状況ファイル(`~/.workstreams`)。開発中の内容が入るため、パソコンの中だけに置きます。
- 実在の会社、人、リポジトリの名前。例はすべて架空です。
