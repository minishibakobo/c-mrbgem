---
name: c-mrbgem-direct
description: c-mrbgemで作ったgemからspinelのruntimeを外して小さく速くする手順。gemのサイズ、RAM、呼び出しの速さが足りない時、「spinelを剥がす」「--direct」「オーバーヘッドを減らす」と言われた時に使う。新しいC libraryを包む時の、adapterの書き方と確かめ方もここ。
---

# spinelを外す

## 1. まずspinel経由で動かし、programと出力を決める

- `ruby c-mrbgem.rb ... -d build` で作り、hostで動かす。
- 外れた関数は、`examples/live`や`examples/kana`のようにC adapterで補う。adapterのheaderには渡せる型だけを書く。
- 正解は、C library自身のテストの表やfixtureから取る。動かした出力をそのまま正解にしない。
- programは、各関数の普通の値に加えて、`nil`になる返り値、型の違う引数、文字列の途中を切り出した引数 (`"abcdef"[1, 3]`) を通す。

## 2. 要るかを測る

firmwareのサイズ、静的RAM (`size -A`の`.data`と`.bss`)、呼び出しの時間を、gemの無い時と比べて測る。
足りていれば、ここで止める。

## 3. `--direct`を付けて作り直す

同じcommandに`--direct`を足す。書き出されるgemは、adapterもRubyから見えるmethodも同じで、spinelの代わりに
`src/<name>_entries.c`がCを直接呼ぶ。手で直さない。直す所があれば、adapterかc-mrbgemを直す。

## 4. 一致を確かめる

- 1と同じprogramを、使うVM (mruby、mruby/c) のhostで両方のgemに走らせ、出力を`diff`する。
- 使う板か、ESP32-S3ならR2P2-dev-harnessのQEMUでも同じprogramを走らせる。
- 2と同じ数字を測り直し、減った分を報告する。QEMUで通っただけの時は「実機で動いた」と書かない。

## 5. まだ足りない時だけ、adapterを直す

- 呼ぶ回数が多いなら、loopをadapterのCに移し、1回の呼び出しでまとめて返す。
- 静的RAMが多いなら、adapterのbufferを減らすか、1つを使い回す。

## 踏みやすい所

- 作り直したら、PicoRubyの`build/<target>/mrbgems/picoruby-<name>`と`lib/libmruby.a`を消してからbuildする。
  gemの場所を変えただけでは古いobjectが残ることがある。
- ESP32でappが2 MBを超える時は、partition表のstorageと`LFS_FLASH_TARGET_OFFSET`を同じ値にする。PicoRubyの
  `flash_hal.c`はpartition表を見ず、既定の`0x210000`を使う。ずれると起動時に`Corrupted dir pair`で落ちる。
