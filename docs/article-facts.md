# 紹介記事を書く時の事実集

c-mrbgemを紹介する文章を書く人とAIのための、確かめた事実と、書いてはいけないこと。数字と使い方の元は`README.md`と、読み上げの始め方の`examples/speech/README.md`で、食い違えばそちらが正しい。

## 一言で

CやC++のライブラリを、短い`mrbgem.rake`を書くだけでPicoRubyから呼べるようにする道具。ライブラリは自分のrepoかdirectoryに置いたまま。bindingはbuildの途中で自動生成する。

## 読者に伝わる要点

1. **repoもbindingも作らない。** 人が書くのは、渡せない型がある時の小さいC adapterと`mrbgem.rake`だけ。生成物はbuild directoryに入り、手元に残らない。
2. **「透過的に見える」の中身。** `mrbgem.rake`が、上流のcodeを決まったcommitで取得し、headerをclangで読み、bindingを書き、普通のmrbgemとしてbuildに渡す。隠れているだけで、仕組みは普通のmrbgem。
3. **実例はPicoRubyの日本語読み上げ。** 漢字かな交じり文を読みに変えるkana-c-mini (C) と、声にするKoyori-TTS Nano (C++) を、1行で組み込む。APIキーも実行時の通信も要らない。
4. **推測しない。** headerから意味が分からない関数は、理由を表示して外す。

c-mrbgemの紹介に載せるcodeは、`README.md`の「Quick start」のskillの呼び方と、「Wrap a library by hand」の`mrbgem.rake`、build_configの1行、Rubyの1行。日本語の読み上げは別の話題として分け、案内する先は`examples/speech/README.md`。

## 開発の流れ (2026-12-26)

- きっかけは、OpenAIのopenai-live-esp32をmrbgemにしたいが、1つずつ作るのは大変、という話。
- 最初はspinel (RubyをCにcompileするcompiler) 経由で動かした。gemごとにruntimeが入り、3つで約470 KB増えた。spinelを外した形では約26 KB。今はこの形だけを持つ。
- 別のライブラリを通すたびに不具合が見つかった。kana-c-miniの`1u`で、enumの値の読み違いが分かった。
- 「PicoRuby」は、Koyoriが英字を1文字ずつ読むので「ピーアイシーオー…」になった。カナで「ピコルビー」と渡すと、音声認識でもそう聞き取れた。

## 書いてよいこと

`README.md`の「What has been checked」の表にあること。環境 (hostかQEMUか) を必ず添える。

## 書いてはいけないこと

- **「examplesが実機で動いた」。** `examples/`は実機で試していない。実機 (M5Stack CoreS3) でスピーカーから鳴ったのは、stackchan-picorubyが自分のadapterで包んだ読み上げ。
- **「1行で板が喋る」。** 1行で入るのは、音のdataを作る所まで。スピーカーへ出す部分 (I2S) は自分で書く。
- **「どんなC / C++でも自動で包める」。** 渡せる型は決まっている。C++のclass、callback、出力bufferにはadapterが要る。
- 速さを自分たちの計測として書くこと。Koyoriの2.58倍速は、Koyori-TTS Nanoの資料の値 (Atom S3R)。

## 権利と表記

- kana-c-miniはMIT (Kyosuke Inoue、ayutaz)。辞書のdataには別の権利表示がある (`examples/kana/README.md`の「Terms」)。
- Koyori-TTS Nanoのcodeは Apache-2.0。モデルと声には専用の条件がある (`examples/koyori/README.md`の「Terms」)。
- 音声を記事で聞かせる時は、完成した記事の一部として載せ、素材として配らない。表記の例: 「音声合成：Koyori-TTS Nano（Koyori）」。
- c-mrbgem自体はMITで、上流のcode、辞書、モデルを含まない。build時に取得するため、上流の条件はc-mrbgemのlicenseを変えない。条件が付くのは、それらを含むfirmwareを他の人に配る時。
- 2つのライブラリの作者への謝辞とlinkを入れる。

## 名前の書き方

c-mrbgem、PicoRuby、mruby、mruby/c、kana-c-mini、Koyori-TTS Nano、ESP32-S3、QEMU。repoは https://github.com/minishibakobo/c-mrbgem
