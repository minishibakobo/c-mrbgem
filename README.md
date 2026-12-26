# c-mrbgem

c-mrbgem turns C and C++ code into a PicoRuby mrbgem. It reads the code's public headers and writes the binding while
PicoRuby is being built, for both PicoRuby VMs, mruby and mruby/c. There is no binding to write by hand, no generated
code to keep, and no repository to make for each library.

Have PicoRuby speak Japanese, with one line in your build_config:

```ruby
conf.gem github: "minishibakobo/c-mrbgem", path: "examples/koyori"
```

```ruby
Kana.start
Koyori.prepare(Kana.read("今日は良い天気です。", Kana::SPOKEN | Kana::NUMBERS))
Koyori.play                     # => 38656, the number of 24 kHz samples
```

The build fetches [kana-c-mini](https://github.com/kyoro/kana-c-mini) (C) and
[Koyori-TTS Nano](https://github.com/yossy79/Koyori-TTS-Nano) (C++), writes the two gems and compiles them. Nothing
goes over the network when the program runs. **[Start here](examples/koyori/README.md)**: from nothing to WAV files on a PC, then
your own project and a board, where the way to the speaker is still yours to write.

## Requirements

- Ruby 3.2 or later, `git`, and `clang` to read the headers, on the machine that builds PicoRuby. A cross compiler
  still compiles the code.
- [spinel-mrbgem](https://github.com/minishibakobo/spinel-mrbgem), whose binding c-mrbgem writes. A gem's `mrbgem.rake` fetches it.

## Your own C in your project

Put the C and an `mrbgem.rake` in a directory of your project, and c-mrbgem beside it as a clone or a submodule:

```
my-project/
  build_config.rb
  vendor/c-mrbgem/
  mrbgems/picoruby-counter/
    mrbgem.rake
    counter.h
    counter.c
```

```ruby
# mrbgems/picoruby-counter/mrbgem.rake
require_relative "../../vendor/c-mrbgem/lib/c_mrbgem"

CMrbgem::Build.gem("counter",
  headers: ["#{__dir__}/counter.h"],
  sources: ["#{__dir__}/counter.c"],
  tool: CMrbgem::Build.fetch("https://github.com/minishibakobo/spinel-mrbgem", "0e97a3ff5aff34ad1ab5e0179b6b43b3079601d4"))
```

```ruby
# build_config.rb
conf.gem gemdir: "#{__dir__}/mrbgems/picoruby-counter"
```

```ruby
c = Counter.new(3)              # counter_t *counter_new(int start);
Counter.add(c, 4) == Counter::OK
Counter.is_even(c)              # => false
```

On mruby the module is there when the VM starts. On mruby/c, `require "counter"` first (this needs `picoruby-require`).

`CMrbgem::Build.gem` takes:

| Argument | |
|---|---|
| `headers:` | the headers whose functions and enum constants Ruby gets. What they include is read for its types only |
| `sources:` | `.c`, `.cc`, `.cpp` and `.cxx` files to build into the gem, with the headers they include. Leave it out when the firmware links the C |
| `includes:`, `defines:`, `libs:` | include directories, macros, and libraries to link |
| `prefix:` | what the Ruby names leave out; `<name>_` when not given |
| `license:` | `spec.license` |
| `tool:` | a checkout of spinel-mrbgem. When the build has already loaded a spinel-mrbgem, that one is used. `0e97a3f` and `eaa6e87` have been tried |
| `direct:` | `false` builds through spinel (see [Cost](#cost)) |

`CMrbgem::Build.fetch(url, sha)` gives a checkout of a git repository at a commit, so a library's code need not be in
your project. `examples/kana/mrbgem.rake` and `examples/koyori/mrbgem.rake` do that. mruby takes one `path:` from a
repository, so `examples/koyori` adds `examples/kana` itself. Both take `tool:` from the environment variable `SPINEL_MRBGEM` when it is
set, for a build that has a spinel-mrbgem of its own.

## What crosses

| C | Ruby |
|---|---|
| integers up to `long`, enums | Integer |
| `bool` | true, false |
| `float`, `double` | Float |
| `const char *` | String; a returned `NULL` is `nil` |
| a pointer to a struct the headers leave incomplete | Integer, the address |

A function with anything else is left out, and the build names it with the reason: `char *` and other pointers to
memory, `void *`, structs, callbacks, variable arguments, `static` functions, `char`, and 64-bit integers. For
such a function, write a small C adapter whose header uses the types above, and add it to `headers:` and `sources:`.
Each example has one.

- A method takes the C function's arguments one for one, and returns what it returns: an error code raises nothing.
- A handle is a plain address. Ruby neither frees it nor checks it, so a wrong one crashes the program.
- A String argument ends at its first NUL byte, and C must not keep its pointer after the call. Binary data cannot be
  returned as a String.
- C must not call the VM. A callback that runs on another task belongs in C.
- C++ is reached through functions its header declares `extern "C"`. A C++ class needs an adapter, and an exception must
  not leave it.
- A name that every Ruby module already has keeps its prefix: `counter_hash` is `Counter.counter_hash`.

## Boards

### ESP32

Add the line to the build_config of the `picoruby-esp32` component. C that an ESP-IDF component already builds needs no
`sources:`; give its header, its include directories and that of the project's `sdkconfig.h`, and the firmware's link
finds the functions.

An app larger than 2 MB, as `examples/koyori` makes it, needs two changes. Give the app partition more room and move
`storage` after it, and define `LFS_FLASH_TARGET_OFFSET` as the new offset of `storage`: PicoRuby does not read it from
the partition table, and a mismatch stops the boot with `Corrupted dir pair`.

### Other boards

Nothing here is specific to the ESP32, and code for the Cortex-M33 has been compiled and linked. No program has run there.

## What has been checked

2026-12-26, PicoRuby 4.1.0.

| | Host, mruby | Host, mruby/c | ESP32-S3 in QEMU, mruby | A real board |
|---|---|---|---|---|
| test fixture | yes | yes | yes | no |
| `examples/live` | yes | yes | yes | no |
| `examples/kana`, 65 readings of kana-c-mini's own table | all right | all right | all right | no |
| `examples/koyori` | yes | yes | yes | no |

- The host's samples are those of the same C++ called without PicoRuby, byte for byte, in the two texts compared.
- The ESP32-S3's samples differ from the host's by 4 of 32,767 at most.
- Offline speech recognition gives back the three texts spoken on the ESP32-S3, but for punctuation.
- QEMU says nothing about speed, sound or peripherals.

## Cost

On an ESP32-S3 firmware (ESP-IDF v5.5.4, mruby VM), three gems (`examples/live`, a binding of `esp_system.h` and the
test fixture) add, their C included:

| | Image |
|---|---|
| `direct: true`, the default of `Build.gem` | 26,192 bytes |
| `direct: false`, through spinel | 469,936 bytes |

Through spinel, each gem carries a copy of spinel's runtime, and its build needs `SPINEL`. The Ruby methods are the
same. The command line below builds through spinel unless `--direct` is given; the skill `c-mrbgem-direct` compares the two.

## The command line

The same gem can be written once, to look at or to build elsewhere:

```sh
SPINEL_MRBGEM=/path/to/spinel-mrbgem ruby c-mrbgem.rb counter.h --source counter.c -o counter -d build --direct
```

```
c-mrbgem <header.h>... [--source file]... [-I dir]... [-D macro]... [--lib name]... [--prefix p] [-o name] [-d out_dir] [--license id] [--direct]
```

## Examples

| | |
|---|---|
| [`examples/koyori`](examples/koyori/README.md) | C++ speech synthesis. One line in a build_config |
| `examples/kana` | Japanese text to its reading. One line in a build_config |
| `examples/live` | the protocol core of [openai-live-esp32](https://github.com/openai/openai-live-esp32): a config struct, callbacks and output buffers behind an adapter |

`examples/live` is built from the command line:

```sh
LIVE_ROOT=/path/to/openai-live-esp32/components/live
CJSON_ROOT=/path/to/cJSON
ruby c-mrbgem.rb $LIVE_ROOT/include/live.h examples/live/live_adapter.h \
  --source $LIVE_ROOT/live.c --source examples/live/live_adapter.c --source $CJSON_ROOT/cJSON.c \
  -I $LIVE_ROOT/include -I $CJSON_ROOT -I examples/live -o live -d build --license Apache-2.0 --direct
```

## Development

```sh
bundle install
bundle exec rake test
```

`test_picoruby_integration.rb` builds PicoRuby with each gem and runs it, when these are set: `PICORUBY_ROOT` (a
PicoRuby checkout), `SPINEL`, `SPINEL_MRBGEM`, and for the examples `LIVE_ROOT`, `CJSON_ROOT`, `KANA_ROOT` and `KOYORI_ROOT`.

The code here is under the MIT License. The libraries it fetches keep their own.
