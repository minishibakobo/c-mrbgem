# CLAUDE.md — c-mrbgem

CとC++の公開headerを読み、PicoRubyのbuildの途中でmrbgemを書くtool。使い方、渡せる型、確かめた範囲は`README.md`。

- `lib/c_mrbgem/header.rb` — headerをclangのASTで読み、渡せる関数、渡せない関数と理由、enumの定数にする
- `lib/c_mrbgem/kernel.rb` — Rubyから見えるmodule、method名、定数
- `lib/c_mrbgem/sources.rb` — gemに入れるCとC++と、それがincludeするheader。`c/`に元の並びで置く。`src/`に`.cpp`を置くと、mrubyがVM全体をC++の例外に切り替えるため
- `lib/c_mrbgem/entries.rb` — Cを直接呼ぶtyped entry。spinel-mrbgemの契約に合わせ、bindingとheaderはspinel-mrbgemが書く
- `lib/c_mrbgem/archives.rb` — gemに入れる`.a`。`archive/`に置き、gemのobjectとまとめて1つのobjectに封じる
- `lib/c_mrbgem/gem.rb` — gemのdirectoryを書く
- `lib/c_mrbgem/build.rb` — `mrbgem.rake`から呼ぶ`CMrbgem::Build` (`gem`、`fetch`、`dir`)。`entries`はVM以外から呼ぶ側 (picoruby-multicore) のため
- `lib/c_mrbgem/cli.rb` — コマンドライン
- `examples/` — `kana`と`koyori`はライブラリを1つずつ包み、`speech`はその2つを足す。どれも`conf.gem github:, path:`でそのまま使われる

## 規約

- commit messageとREADMEは英語、実装はRuby。コメントは`#:`の型と、class・module・methodの説明だけ (spinel-mrbgemと同じ)。
- **spinel、spinel-mrbgem、上流のライブラリの版を`lib/`に書かない。** 版は、gemを定義する`mrbgem.rake`が選ぶ。`examples/`は使う側の見本なので、そこにはcommitを書く。
- **headerから分からないことを推測しない。** bufferの向き、所有権、エラーの意味は、関数を外して理由を出し、C adapterに任せる。
- **生成物も上流のcodeもcommitしない。** 音声、辞書、モデルの重みも同じ。
- **確かめた範囲を超えて書かない。** `README.md`の「What has been checked」に、host、QEMU、実機を分けて書く。実機で動かすまで「実機で動いた」と書かない。
- 読み上げの始め方は`examples/speech/README.md`に書き、`README.md`からlinkする。
- READMEの数字、使い方、確かめた範囲を変えたら、`docs/article-facts.md`も合わせる。紹介記事は別のAIがそれらから書くため。

## 変えた時に確かめること

- `bundle exec rake test`。`lib/`か`examples/`を変えたら、環境変数を全部渡して`test_picoruby_integration.rb`も回す (READMEの「Development」)。
- サイズか速度を変えた時は、skill `c-mrbgem-wrap`の5の手順で測る。
