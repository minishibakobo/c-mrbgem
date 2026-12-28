---
name: c-mrbgem-wrap
description: CやC++のライブラリのラッパーをPicoRubyのmrbgemとして作る。ライブラリのgitのURLか手元のpathを渡して使う。mrbgem.rakeだけで済めばそれで終え、包めない関数が要る時は、ライブラリを読んで小さなC (adapter) を書く。「このC libraryをPicoRubyで使いたい」「c-mrbgemが関数を外した」「adapterを書きたい」、包んだgemのサイズ、RAM、速さが足りない時に使う。
argument-hint: <ライブラリのURLかpath> [使いたい機能]
---

# CやC++のライブラリを包む

渡されたライブラリを、使う人のプロジェクトのmrbgemにする。書くfileは少ないほどよい。`mrbgem.rake`だけで済むなら、それで終える。

c-mrbgemの`README.md`を先に読む。引数、渡せる型、外れる関数の理由はそこにある。

## 1. ライブラリを知る

- URLなら、scratchにcloneして読む。使うcommitは、最新のrelease tagか、無ければ既定branchの先頭を、40桁のshaで決める。
- 公開header、それを実装するsource、要るmacroとinclude pathを、READMEとbuildの定義 (Makefile、CMakeLists.txt) から選ぶ。testとsampleのsourceは入れない。
- `.a`で配られるもの、Rustなどほかの言語のものは、C headerと、buildのtargetごとの`.a`を用意し、`archives:`に渡す (READMEの「A static library」)。
- licenseを確かめ、`license:`に書く。
- 使う機能が言われていなければ、公開headerの全部を対象にする。

## 2. `mrbgem.rake`を書いてbuildする

- 置き場所は`mrbgems/picoruby-<name>/mrbgem.rake`。形はREADMEの「Wrap a library」。URLなら`CMrbgem::Build.fetch`、手元のものならそのpath。ライブラリのcodeを使う人のプロジェクトに写さない。
- build_configに`conf.gem gemdir:`の1行を足す。
- buildは、そのプロジェクトのやり方で行う。板だけを対象にするプロジェクトでは、hostのbuildを一時directoryに作って確かめる。
- `c-mrbgem: left out <関数>: <理由>`の行を集める。

使いたい関数が外れていなければ、4へ進む。外れた関数を残らず包もうとしない。使う機能に要るものだけを3で扱う。どれが要るか決められない時は、外れた関数の一覧を見せて聞く。

## 3. 外れた関数のために小さなCを書く

headerに無いことは、ライブラリの実装、README、test、sampleを読んで決める。読んでも決まらないことは、推測で埋めずに聞く。

| 外れた理由 | adapterでの直し方 | 見本 |
|---|---|---|
| Cが書き込むbuffer | bufferをadapterに`static`で持ち、`const char *`で返す。大きさはライブラリの上限の定数から取る | `examples/kana` |
| 0のbyteを含むdata | 16進の文字列に分けて返すか、1つずつ整数で返す | `examples/koyori`の`koyori_pcm` |
| 結果を書き込むpointer (`int *`) | 結果をadapterに残し、読む関数を別に置く | `examples/kana`の`kana_status` |
| callback | adapterが受けて値を残し、Rubyから読みに行く。VMをcallbackから呼ばない。別のtaskから来る時は、受け渡しを排他する | `examples/live` |
| 中身を公開している構造体 | 項目を引数で受けてadapterで組み立てる。返す時は項目ごとの関数にする | `examples/live`の`live_session_new` |
| 64 bitの整数 | 32 bitに収まる単位に直すか、上位と下位に分ける | |
| 可変長引数、`static`、`inline`、macro | 使う形に固定した普通の関数にする | |
| C++のclass | `extern "C"`の関数から使う。例外を外に出さない | `examples/koyori` |

- `mrbgems/picoruby-<name>/`に`<name>_adapter.h`と`.c` (C++なら`.cpp`) を置き、`headers:`と`sources:`に足す。`includes:`に`__dir__`とライブラリのincludeを足す。
- 関数名は`<name>_`で始める。headerには渡せる型だけを書く。
- 失敗は、文字列なら`NULL`、整数ならライブラリのerror codeで返す。長さは必ず確かめ、溢れたら失敗にする。
- 長すぎる入力や壊れた入力でライブラリが範囲外を読み書きするなら、adapterで先に調べて失敗にする。上限は実装の定数から取る。
- `static`のbufferは次の呼び出しで上書きされる。同時に2つ使う機能なら、handleごとに持つ。

## 4. Rubyから呼んで確かめる

- 正解は、ライブラリ自身のtestやREADMEの例から取る。動かした出力をそのまま正解にしない。
- 各関数の普通の値に加えて、失敗する値、`nil`になる返り値、型の違う引数、文字列の途中を切り出した引数 (`"abcdef"[1, 3]`) を通す。
- 使うVM (mruby、mruby/c) のhostで走らせる。mruby/cでは先に`require "<name>"`。
- 報告には、足したfile、Rubyから呼べるmethod、外したままの関数と理由、確かめた環境を書く。hostやQEMUで通っただけの時は「実機で動いた」と書かない。

## 5. サイズ、RAM、速さが足りない時だけ

gemの無い時と比べて、firmwareのサイズ、静的RAM (`size -A`の`.data`と`.bss`)、呼び出しの時間を測ってから直す。

- 呼ぶ回数が多いなら、loopをadapterに移し、1回の呼び出しでまとめて返す。
- 静的RAMが多いなら、adapterのbufferを減らすか、1つを使い回す。

## 踏みやすい所

- 書き出されたgemは手で直さない。直す所は`mrbgem.rake`かadapterにある。
- buildが途中で失敗すると、前の実行fileが残る。終了statusを見てから動かす。
- gemを作り直したのに古い動きのままなら、PicoRubyの`build/<target>/mrbgems/picoruby-<name>`と`lib/libmruby.a`を消してからbuildする。
- ESP32でappが2 MBを超える時は、partition表の`storage`と`LFS_FLASH_TARGET_OFFSET`を同じ値にする。PicoRubyの`flash_hal.c`はpartition表を見ず、既定の`0x210000`を使う。ずれると起動時に`Corrupted dir pair`で落ちる。
