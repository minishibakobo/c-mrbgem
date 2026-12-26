# CLAUDE.md — c-mrbgem

Cの公開headerを読み、そのCを呼ぶRuby kernelを書いて、spinel-mrbgemでPicoRuby mrbgemにするtool。使い方と渡せる型は`README.md`。

- `lib/c_mrbgem/header.rb` — headerをclangのASTで読み、渡せる関数、渡せない関数と理由、enumの定数にする
- `lib/c_mrbgem/kernel.rb` — spinelの`ffi_func`とmodule methodのRuby、定数のmrblib
- `lib/c_mrbgem/sources.rb` — gemに入れるCとC++と、それがincludeするheader。`c/`に元の並びで置く。`src/`に`.cpp`を置くと、mrubyがVM全体をC++の例外に切り替えるため
- `lib/c_mrbgem/direct.rb` — `--direct`: spinelを使わず、Cを直接呼ぶtyped entryとbindingのgem
- `lib/c_mrbgem/gem.rb` — spinel-mrbgemを呼び、Cと定数を足す
- `lib/c_mrbgem/cli.rb` — コマンドライン

## 規約

- commit messageは英語、実装はRuby。コメントは`#:`の型と、class・module・methodの説明だけ (spinel-mrbgemと同じ)。
- **spinelとspinel-mrbgemの版をここでpinしない。** libraryなので、版はgemを組むprojectが選ぶ。
- **headerから分からないことを推測しない。** bufferの向き、所有権、エラーの意味は、関数を外して理由を出し、C adapterに任せる。
- **生成物をcommitしない。** 人が持つのはadapterとコマンドだけ。
- 上流のCもcommitしない。pathで受け取る。

## 二段構え

1. このtoolで速く動かす。spinelのruntimeが載る (READMEの「Cost」)。
2. サイズか速度が実測で足りないgemだけ、`--direct`でspinelを外す。同じprogramを両方で走らせ、出力の一致を確かめる。手順はskill `c-mrbgem-direct`。
