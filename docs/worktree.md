# worktree ごとの実行環境を用意する

同じアプリを複数の worktree で同時に動かすと、ポートと DB がぶつかります。また、`.env` のような git 管理外のファイルは、新しい worktree に入りません。開発するリポジトリに次の3つを一度だけ用意すると、worktree ごとに自動でそろいます。

## 1. コピーするファイルを決める

リポジトリの直下に `.worktreeinclude` を作り、コピーするファイルを `.gitignore` と同じ書き方で並べます。gitignore されているファイルだけが対象です。`node_modules` のような大きいものは入れず、worktree の中でインストールします。

```text
.env
.env.local
```

## 2. 割り当てる値を決める

リポジトリの直下に `worktree.env.template` を作り、コミットします。秘密の値は書きません。

```sh
PORT={{port 3000}}
API_PORT={{port 3001}}
DB_NAME=app_dev_{{id}}
TEST_DB_NAME=app_test_{{id}}
```

| 書き方 | 入る値 |
| --- | --- |
| `{{port 3000}}` | 3000 + 10 × worktree の番号。1つ目の worktree は 3010、2つ目は 3020 |
| `{{id}}` | worktree だけの名前。例: `feature_login_1854872914` |

結果は worktree の直下の `.env.worktree` に書かれます。メインのチェックアウトには何も割り当てないので、いつもの値で動きます。引用符は使えません。

## 3. `.gitignore` に足す

```text
.env.worktree
.claude/worktrees/
```

## アプリに値を渡す

- **Claude が Bash で起動するとき:** フックが環境変数に入れるので、何もしなくて構いません。多くのライブラリは、`.env` より環境変数を優先します。優先しないアプリでは、起動手順を直します。
- **自分のターミナルで起動するとき:** `set -a; . ./.env.worktree; set +a` を先に実行します。
- **Claude Desktop のプレビューで起動するとき:** フックの環境変数は届きません。DB 名は、起動コマンドの中で `.env.worktree` から読みます。ポートは Desktop が空きを選び、`PORT` で渡します。

DB の作成とマイグレーションは、アプリごとに違うので自動では行いません。手順を、そのリポジトリの CLAUDE.md に書いておきます。worktree を消しても DB は残るので、不要になったら手で消します。

## T3 Code で使うとき

`.worktreeinclude` は、Claude Code が作る worktree でだけ読まれます。T3 Code が worktree を作る場合は、プロジェクトのスクリプトに次を登録し、worktree の作成時に実行する設定(`runOnWorktreeCreate`)にします。足りないファイルのコピーと値の割り当てを、まとめて行います。

```sh
sh ~/.claude/scripts/worktree-env.sh
```
