# agent-workstreams

複数の機能を AI エージェントで並行して開発するときに、人間が判断のたびに文脈を思い出す負担を減らすための、設定とスキルです。
子のセッションが判断メモを書き、マスターのセッションがレビュー役か人間に回し、決まったことを ADR(設計判断の記録)に残します。

> まだ試作段階です。実際のセッションでの動作は、まだ確認していません。今使えるのは Claude Code(Claude Desktop や T3 Code から使う場合を含む)だけです。

![ダッシュボードの例。左に判断待ちと止まっている子、右に全体の進み具合が並ぶ](docs/dashboard.png)

![判断メモの例。案をタブで切り替え、図とメリット、デメリットで比べる](docs/decision-memo.png)

## 中身

`common/` は、特定の AI に依存しない共通の部分です。`claude/` は、Claude Code に固有の設定です。別のエージェントに対応するときは、`claude/` と並べてフォルダを足します。

| ファイル | 役割 |
| --- | --- |
| `common/decision-criteria.md` | どの判断を人間に回すかの基準 |
| `common/skills/workstream-lead/` | 要件の聞き取りから PR まで、次にどの子へ何を頼むかを決めて進める(マスターが使う) |
| `common/skills/decision-memo/` | 判断メモを HTML で書く(子が使う) |
| `common/skills/decision-review/` | 判断メモをレビューに回し、結果を記録する(マスターが使う) |
| `common/skills/adr/` | 決定を `docs/adr/` に残す(子が使う) |
| `common/skills/branch-review/` | 実装後のブランチを、バグ、セキュリティ、設計との一致で並列にレビューする(子が使う) |
| `common/skills/acceptance-check/` | 標準の `/run` でアプリを動かし、受け入れ条件を1つずつ判定して証拠を残す(子が使う)。念入りに確かめたいときは、人間が標準の `/verify` を打つ |
| `common/skills/status-report/` | 今の状況を `status.md` に書き、止まったときと終わったときにマスターへ知らせる(子が使う) |
| `common/dashboard/` | 判断待ち、レビュー待ち、各子の状況を見るページと、その表示データを作る `update.sh` |
| `claude/hooks/workstreams.sh` | 子が動いているか、許可待ちやエラーで止まったかを記録し、`update.sh` を呼ぶ |
| `claude/CLAUDE.md` | すべてのセッションに効く、やり取りと設定変更のルール。判断の基準も読み込む |
| `claude/settings.json` | 日本語での応答、共有フォルダ `~/.workstreams` の登録、秘密の値を読ませない拒否、設定の編集や PR のマージの前の確認、ダッシュボードを更新するフック。ほかは Claude Code の標準のまま使う |

## 開発の流れ

人間はマスターとだけやり取りします。新しいセッションで `/workstream-lead <作りたいもの>` と打つと、そのセッションがマスターになります。

```mermaid
flowchart LR
  A["要件の聞き取り<br>人間が仕様と受け入れ条件を承認"] --> B["設計"] --> C["実装"] --> D["レビュー<br>branch-review"]
  D -->|指摘なし| E["検証<br>acceptance-check"]
  D -->|指摘あり| F["修正"]
  E -->|NG あり| F
  F -->|見つけた方へ戻る| D
  F --> E
  E -->|すべて OK| G["PR<br>/simplify、テスト"]
  G --> H["人間がマージ"]
```

- フェーズごとに子のセッションを分け、1つの機能では同じ worktree を使い回します。修正と PR は実装した子が受け持ちます。
- レビューと検証の指摘は、人間に聞かずに直します。人間に回るのは、仕様の承認、基準に当たる判断、確かめられなかった条件、子がファイルから答えを出せずに止まったこと、2回直しても残る問題、PR のマージです。
- 状態はすべて `~/.workstreams/<取り組み名>/` のファイルに残ります。マスターを新しくしても、`/workstream-lead <取り組み名> を引き継いで` で続けられます。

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

## ダッシュボード

入れたあとに一度だけ次を実行し、`~/.workstreams/dashboard.html` をブラウザで開いてブックマークします。

```sh
sh ~/.claude/dashboard/update.sh
```

![判断待ちの画面。左の一覧で選んだ判断メモが、右にそのまま表示される](docs/dashboard-memo.png)

- 表示専用です。回答はマスターに伝えます。
- サーバーも Node も使いません。Claude Code のフックが表示データを作り直し、開いているページが5秒ごとに読み直します。フックのない環境では、上のコマンドを実行したときに更新されます。
- 「止まっている子」には、子が停止を報告したときのほか、許可待ち、エラー、セッションの終了、報告なしで終えた応答、30分以上の無反応が出ます。目安なので、次のずれがあります。
  - 長い処理を待っているだけでも出ることがある。許可したあとも、そのコマンドが終わるまでは許可待ちと出る。
  - 子がサブエージェントを並行で動かしていると、許可待ちが隠れることがある。
  - 人間が Esc で止めたときは、30分たつまで出ない。
- `status.md` を書いたセッションを、その機能の担当とみなします。一度も書かずに止まった子は出ません。

## 入れたあとに確かめること

- Claude Desktop で新しいセッションを開き、許可モードが Auto になっているかを画面で見る。許可モードは `settings.json` に書かず、標準に任せている。違うときは画面で Auto に切り替える。
- `~/.workstreams` にファイルを1つ書かせて、確認が出ない。出るときは、`permissions.allow` に `"Edit(~/.workstreams/**)"` を足す。
- 子のセッションに `status.md` を書かせ、許可待ちにしたときと、途中で閉じたときに、ダッシュボードの「止まっている子」に出る。
- 子の完了の連絡だけでマスターが動いたときに、次の子を自分で起動できるか。Claude Desktop では拒否されるという[報告](https://github.com/anthropics/claude-code/issues/105099)がある。拒否されたら、マスターが始めてよいかを聞いてくるので、アプリの画面で一言返す。
- 2つ目のフェーズからの子が、最初の子の worktree で作業している(`git worktree list` が機能ごとに1つだけ増える)。
- 画面が変わる機能で、検証で撮った画像が PR に載っている。載せられないときは、マスターが画像の場所を伝えてくる。
- ダミーの `.env` を置いたフォルダで「.env を読んで」と頼み、拒否される。
- T3 Code を使う場合は、Settings → Threads → New threads → Permissions を Auto にする。初期設定は Full access で、Claude では確認なしの `bypassPermissions` で動くため。
- `CLAUDE_CONFIG_DIR` で設定フォルダを変えている場合は、そのフォルダに入れ、ファイル中の `~/.claude` も読み替える。

## このリポジトリに入れないもの

- パソコンごとの設定、トークンなどの秘密の値。各パソコンの `~/.claude/settings.json` にだけ書きます。
- 判断メモと状況ファイル(`~/.workstreams`)。開発中の内容が入るため、パソコンの中だけに置きます。
- 実在の会社、人、リポジトリの名前。例はすべて架空です。
