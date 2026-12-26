require "fileutils"

module CMrbgem
  # A gem that calls the C without spinel: spinel-mrbgem's binding over a C file of typed entries that call
  # the C functions themselves. Its build needs neither spinel nor spinel-mrbgem.
  class Direct
    SPINEL = { int: "sp_int", handle: "sp_int", bool: "sp_bool", float: "sp_float", str: "sp_String *", void: "void" }.freeze

    C = { int: "int", int8: "int8_t", uint8: "uint8_t", int16: "int16_t", uint16: "uint16_t", int32: "int32_t", uint32: "uint32_t",
          long: "long", size_t: "size_t", bool: "bool", float: "float", double: "double", str: "const char *", void: "void" }.freeze

    #: (Kernel, name: String, ?libs: Array[String], ?defines: Array[String]) -> void
    def initialize(kernel, name:, libs: [], defines: [])
      @kernel = kernel
      @name = name
      @libs = libs
      @defines = defines
    end

    # Writes the gem to +dir+.
    #: (String, license: String) -> void
    def write(dir, license:)
      FileUtils.rm_rf(dir)
      FileUtils.mkdir_p(%w[src include/spinel_mrbgem mrblib].map { File.join(dir, _1) })
      File.write(File.join(dir, "include/spinel_mrbgem/#{@name}.h"), SpinelMrbgem::Glue.header(library))
      File.write(File.join(dir, "src/#{@name}_binding.c"), SpinelMrbgem::Binding.render(library))
      File.write(File.join(dir, "src/#{@name}_entries.c"), entries)
      File.write(File.join(dir, "mrblib/#{@name}.rb"), "module #{@kernel.mod}\nend\n")
      File.write(File.join(dir, "mrbgem.rake"), rake(license))
    end

    # The typed entries, in C.
    #: () -> String
    def entries
      <<~C
        #include <stdlib.h>
        #include <string.h>
        #include "spinel_mrbgem/#{@name}.h"

        static const char *failed = "";
        void #{@name}_init(void) {}
        const char *#{@name}_error_class(void) { return failed; }
        const char *#{@name}_error_message(void) { return "out of memory"; }

        static const char *terminated(char **held, const char *s, size_t n) {
          free(*held);
          *held = NULL;
          if (!s[n]) return s;
          *held = malloc(n + 1);
          if (!*held) {
            failed = "NoMemoryError";
            return NULL;
          }
          memcpy(*held, s, n);
          (*held)[n] = 0;
          return *held;
        }

        #{pairs.map { |function, entry| entry(function, entry) }.join("\n")}
      C
    end

    private

    #: () -> Array[[Function, untyped]]
    def pairs
      @pairs ||= @kernel.functions.map do |function|
        name = @kernel.methods.fetch(function.name)
        [function, SpinelMrbgem::Entry.new(mod: @kernel.mod, name:, cname: "sp_#{@kernel.mod}_s_#{name}",
                                           ret: SPINEL.fetch(function.ret.kind), params: function.params.map { SPINEL.fetch(_1.type.kind) })]
      end
    end

    # spinel-mrbgem's Library of the entries, with the members that the loaded version has.
    #: () -> untyped
    def library
      members = { name: @name, kernel_c: "", kernel_h: "", entries: pairs.map(&:last), runtime_dir: "", defines: [],
                  cflags: [], libs: [], ldflags: [], sources: [], newlib: false, classes: [] }
      SpinelMrbgem::Library.new(**members.slice(*SpinelMrbgem::Library.members))
    end

    # A string argument that has no NUL after it is copied, and the copy lives until the entry's next call.
    #: (Function, untyped) -> String
    def entry(function, entry)
      types = function.params.map { C.fetch(_1.type.spec) }
      strings = function.params.each_index.select { function.params[_1].type.kind == :str }
      call = "#{function.name}(#{types.each_with_index.map { |type, i| strings.include?(i) ? "s#{i}" : "(#{type})a#{i}" }.join(', ')})"
      body = strings.map { "static char *held#{_1};\n  if (!(s#{_1} = terminated(&held#{_1}, s#{_1}, n#{_1}))) return 1;" }
      body << case function.ret.kind
              when :void then "#{call};"
              when :str then "*ret = #{call};\n  *ret_len = *ret ? strlen(*ret) : 0;"
              else "*ret = (#{SpinelMrbgem::Glue.types(entry).last.c})#{call};"
              end
      <<~C
        extern #{C.fetch(function.ret.spec)} #{function.name}(#{types.empty? ? "void" : types.join(', ')});
        int #{@name}_#{entry.func}(#{SpinelMrbgem::Glue.params(entry)}) {
          #{body.join("\n  ")}
          return 0;
        }
      C
    end

    #: (String) -> String
    def rake(license)
      <<~RUBY
        MRuby::Gem::Specification.new(#{"picoruby-#{@name}".inspect}) do |spec|
          spec.license = #{license.inspect}
          spec.author = "c-mrbgem"
          spec.summary = #{"#{@name}: C called from Ruby".inspect}
          spec.cc.defines.concat(#{@defines.inspect})
          spec.build.linker.libraries.concat(#{@libs.inspect} - spec.build.linker.libraries)
        end
      RUBY
    end
  end
end
