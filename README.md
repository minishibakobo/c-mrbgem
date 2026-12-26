# c-mrbgem

c-mrbgem packs C code as a PicoRuby mrbgem. It reads the code's public headers, writes the Ruby that calls
each function, and has [spinel-mrbgem](https://github.com/minishibakobo/spinel-mrbgem) build the gem for both
PicoRuby VMs, mruby and mruby/c.

```sh
ruby c-mrbgem.rb counter.h --source counter.c -o counter -d build
```

```ruby
c = Counter.new(3)              # counter_t *counter_new(int start);
Counter.add(c, 4) == Counter::OK
Counter.is_even(c)              # => false
```

## Requirements

- Ruby 3.2 or later, and `clang` to read the headers.
- `SPINEL_MRBGEM`: a checkout of spinel-mrbgem.
- `SPINEL` (or `PATH`): a spinel that this spinel-mrbgem works with. The PicoRuby build of the gem needs it too.

c-mrbgem pins neither. The project that builds the gem chooses both versions.

## Usage

```
c-mrbgem <header.h>... [--source file.c]... [-I dir]... [-D macro]... [--lib name]... [--prefix p] [-o name] [-d out_dir] [--license id]
```

- **Headers**: the functions and enum constants these files declare. What they include is read for its types only.
- **`--source`**: a `.c` file to build into the gem. The headers it includes come with it. Without `--source`,
  the gem holds the binding alone and the firmware or `--lib` links the C.
- **`--lib`**: a library that the build links.
- **`--prefix`**: what the Ruby names leave out. The default is `<name>_`.
- **`-o`**: the gem name (`picoruby-<name>`) and the module (`my_dev` is `MyDev`). The default is the first header's name.

Add the gem to your build_config with `conf.gem gemdir: "/path/to/build/picoruby-counter"`. On mruby/c, call
`require "counter"` first.

## What crosses

| C | Ruby |
|---|---|
| integers up to `long`, enums | Integer |
| `bool` | true, false |
| `float`, `double` | Float |
| `const char *` | String; a returned `NULL` is `nil` |
| a pointer to a struct the headers leave incomplete | Integer, the address |

A function with anything else is left out, and c-mrbgem names it with the reason: `char *` and other pointers to
memory, `void *`, structs, callbacks, variable arguments, `static` functions, `char`, and 64-bit integers. For
such a function, write a C adapter whose header uses the types above, and pass both like the rest.
`examples/live` does this.

- A method takes the C function's arguments one for one, and returns what it returns: an error code raises nothing.
- A handle is a plain address. Ruby neither frees it nor checks it, so a wrong one crashes the program.
- A String argument ends at its first NUL byte, and C must not keep its pointer after the call.
- C must not call the VM. A callback that runs on another task belongs in C.
- A name that every Ruby module already has keeps its prefix: `counter_hash` is `Counter.counter_hash`.

## Cost

The gem carries spinel's runtime. For six functions of `examples/live`'s library on mruby, against a binding written
by hand in C (2026-12-26, spinel `26b67777`):

| | c-mrbgem's way | By hand |
|---|---|---|
| Flash, Cortex-M33 `-Os` | 430,020 bytes | 263,744 bytes |
| Static RAM, Cortex-M33 | 41,572 bytes | 19,904 bytes |
| One `live_session_state` call, x86-64 | 43 ns | 22 ns |

The Cortex-M33 figures are sizes of a linked image that was not run. Heap was not measured.

## Example

`examples/live` packs the protocol core of [openai-live-esp32](https://github.com/openai/openai-live-esp32).
Its adapter covers the functions that take a config struct, callbacks or an output buffer. `prog.rb` walks a
session through its states without a network, and `prog.out` is its output.

```sh
LIVE_ROOT=/path/to/openai-live-esp32/components/live
CJSON_ROOT=/path/to/cJSON
ruby c-mrbgem.rb $LIVE_ROOT/include/live.h examples/live/live_adapter.h \
  --source $LIVE_ROOT/live.c --source examples/live/live_adapter.c --source $CJSON_ROOT/cJSON.c \
  -I $LIVE_ROOT/include -I $CJSON_ROOT -I examples/live -o live -d build --license Apache-2.0
```

The gem then holds copies of those sources, under their own licenses.

## Development

```sh
bundle install
bundle exec rake test
```

`test_picoruby_integration.rb` builds PicoRuby with each gem and runs it. It needs `SPINEL`, `SPINEL_MRBGEM` and
`PICORUBY_ROOT` (a PicoRuby checkout), and for the example `LIVE_ROOT` and `CJSON_ROOT`.
